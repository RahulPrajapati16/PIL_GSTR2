CLASS zlep_cl_gstr2_json DEFINITION
  PUBLIC
  FINAL
  CREATE PUBLIC.

  PUBLIC SECTION.

    METHODS gen_json
      IMPORTING
        VALUE(iv_companycode)        TYPE bukrs
        VALUE(iv_fiscalyear)         TYPE gjahr
        VALUE(iv_accountingdocument) TYPE belnr_d
      RETURNING
        VALUE(rv_json)               TYPE string
      RAISING
        cx_static_check.

  PRIVATE SECTION.

    METHODS escape_json
      IMPORTING
        iv_value        TYPE string
      RETURNING
        VALUE(rv_value) TYPE string.

    METHODS number_text
      IMPORTING
        iv_value        TYPE decfloat34
      RETURNING
        VALUE(rv_value) TYPE string.

ENDCLASS.



CLASS zlep_cl_gstr2_json IMPLEMENTATION.


  METHOD escape_json.

    rv_value = iv_value.

    REPLACE ALL OCCURRENCES OF '\' IN rv_value WITH '\\'.
    REPLACE ALL OCCURRENCES OF '"' IN rv_value WITH '\"'.
    REPLACE ALL OCCURRENCES OF cl_abap_char_utilities=>cr_lf
      IN rv_value WITH '\n'.
    REPLACE ALL OCCURRENCES OF cl_abap_char_utilities=>newline
      IN rv_value WITH '\n'.
    REPLACE ALL OCCURRENCES OF cl_abap_char_utilities=>horizontal_tab
      IN rv_value WITH '\t'.

  ENDMETHOD.


  METHOD number_text.

    rv_value = |{ iv_value NUMBER = RAW }|.

    IF rv_value IS INITIAL.
      rv_value = '0'.
    ENDIF.

  ENDMETHOD.


  METHOD gen_json.

    DATA:
      ls_header       TYPE zlep_gstr2_h,
      lt_items        TYPE STANDARD TABLE OF zlep_gstr2_i,
      lv_invoice_date TYPE string,
      lv_supplier     TYPE string,
      lv_receiver     TYPE string,
      lv_fp           TYPE string,
      lv_invoice_no   TYPE string,
      lv_pos          TYPE string,
      lv_plant        TYPE string,
      lv_supply_type  TYPE string,
      lv_reverse      TYPE string,
      lv_invoice_type TYPE string,
      lv_doc_type     TYPE string,
      lv_section_tag  TYPE string,
      lv_ctin         TYPE string,
      lv_ntty         TYPE string,
      lv_t_id         TYPE string,
      lv_invoice_json TYPE string,
      lv_items_json   TYPE string,
      lv_item_json    TYPE string,
      lv_section_json TYPE string,
      lv_invoice_val  TYPE string,
      lv_taxable      TYPE string,
      lv_cgst         TYPE string,
      lv_sgst         TYPE string,
      lv_igst         TYPE string,
      lv_rate         TYPE string,
      lv_qty          TYPE string,
      lv_item_typ     TYPE string,
      lv_item_no      TYPE i.

    "------------------------------------------------------------
    " Read GSTR2 header
    "------------------------------------------------------------

    SELECT SINGLE *
      FROM zlep_gstr2_h
      WHERE companycode        = @iv_companycode
        AND fiscalyear         = @iv_fiscalyear
        AND accountingdocument = @iv_accountingdocument
      INTO @ls_header.

    IF sy-subrc <> 0.
      RAISE EXCEPTION TYPE cx_sy_no_handler.
    ENDIF.

    "------------------------------------------------------------
    " Read GSTR2 items
    "------------------------------------------------------------

    SELECT *
      FROM zlep_gstr2_i
      WHERE companycode        = @iv_companycode
        AND fiscalyear         = @iv_fiscalyear
        AND accountingdocument = @iv_accountingdocument
      ORDER BY accountingdocumentitem
      INTO TABLE @lt_items.

    IF lt_items IS INITIAL.
      RAISE EXCEPTION TYPE cx_sy_no_handler.
    ENDIF.

    "------------------------------------------------------------
    " Header mapping
    "------------------------------------------------------------

    lv_supplier = escape_json( CONV string( ls_header-supplier_gstr ) ).
    lv_receiver = escape_json( CONV string( ls_header-receiver_gstin ) ).
    lv_fp       = escape_json( CONV string( ls_header-fp ) ).
    lv_t_id     = escape_json( CONV string( ls_header-accountingdocument ) ).

    lv_invoice_no = escape_json(
      CONV string( ls_header-supplier_invoice )
    ).

    lv_plant = escape_json(
      CONV string( ls_header-receiver_plant )
    ).

    "Place of supply: first two characters of supplier GSTIN or supplier region
*    IF strlen( ls_header-supplier_gstr ) >= 2
*       AND ls_header-supplier_gstr <> 'URP'.
*      lv_pos = ls_header-supplier_gstr+0(2).
*    ELSE.
*      lv_pos = ls_header-supplier_region.
*    ENDIF.

    IF strlen( ls_header-Receiver_GSTIN ) >= 2
      AND ls_header-Receiver_GSTIN <> 'URP'.
      lv_pos = ls_header-Receiver_GSTIN+0(2).
    ELSE.
      lv_pos = ls_header-Receiver_Region.
    ENDIF.

    lv_pos = escape_json( lv_pos ).

    "------------------------------------------------------------
    " Invoice date: DD-MM-YYYY
    "------------------------------------------------------------

    lv_invoice_date =
      |{ ls_header-documentdate+6(2) }-| &&
      |{ ls_header-documentdate+4(2) }-| &&
      |{ ls_header-documentdate+0(4) }|.

    "------------------------------------------------------------
    " Supply type, invoice attributes and section classification
    "------------------------------------------------------------

    lv_supply_type = escape_json(
      CONV string( ls_header-sply_ty )
    ).

    lv_reverse = escape_json(
      CONV string( ls_header-rev_chrg )
    ).

    lv_invoice_type = escape_json(
      CONV string( ls_header-inv_typ )
    ).

    lv_doc_type = to_upper( CONV string( ls_header-type ) ).

    CASE lv_doc_type.
      WHEN 'B2B'.
        lv_section_tag = 'b2b'.
        lv_ctin        = lv_supplier.
      WHEN 'B2BUR'.
        lv_section_tag = 'b2bur'.
        lv_ctin        = ''.
      WHEN 'CDN'.
        lv_section_tag = 'cdn'.
        lv_ctin        = lv_supplier.
      WHEN 'CDNUR'.
        lv_section_tag = 'cdnur'.
        lv_ctin        = ''.
      WHEN OTHERS.
        IF ls_header-supplier_gstr IS NOT INITIAL
           AND ls_header-supplier_gstr <> 'URP'.
          lv_section_tag = 'b2b'.
          lv_ctin        = lv_supplier.
        ELSE.
          lv_section_tag = 'b2bur'.
          lv_ctin        = ''.
        ENDIF.
    ENDCASE.

    "------------------------------------------------------------
    " Invoice total (absolute value for CDN/CDNUR credit notes)
    "------------------------------------------------------------

    lv_invoice_val = number_text(
      abs( CONV decfloat34( ls_header-totalamount ) )
    ).

    "------------------------------------------------------------
    " Build invoice items
    "------------------------------------------------------------

    CLEAR:
      lv_items_json,
      lv_item_no.

    LOOP AT lt_items INTO DATA(ls_item).

      lv_item_no = lv_item_no + 1.

      DATA(lv_hsn) = escape_json(
        CONV string( ls_item-hsncode )
      ).

      DATA(lv_unit) = escape_json(
        CONV string( ls_item-uqc )
      ).

      DATA(lv_material) = escape_json(
        CONV string( ls_item-itemdescription )
      ).

*      lv_item_typ = COND string(
*        WHEN ls_item-service = 'Y' THEN 'S'
*        ELSE 'G'
*      ).

      lv_item_typ = ls_item-Service.

      lv_qty = number_text(
        abs( CONV decfloat34( ls_item-quantity ) )
      ).

      lv_taxable = number_text(
        abs( CONV decfloat34( ls_item-taxablevalue ) )
      ).

      lv_cgst = number_text(
        abs( CONV decfloat34( ls_item-cgstamount ) )
      ).

      lv_sgst = number_text(
        abs( CONV decfloat34( ls_item-sgstamount ) )
      ).

      lv_igst = number_text(
        abs( CONV decfloat34( ls_item-igstamount ) )
      ).

      "Use the available tax rate according to the tax type
      IF ls_item-igst_per IS NOT INITIAL.
        lv_rate = number_text(
          CONV decfloat34( ls_item-igst_per )
        ).
      ELSEIF ls_item-cgst_per IS NOT INITIAL.
        lv_rate = number_text(
          CONV decfloat34( ls_item-cgst_per )
          + CONV decfloat34( ls_item-sgst_per )
        ).
      ELSE.
        lv_rate = '0'.
      ENDIF.

      "----------------------------------------------------------
      " Item JSON
      "----------------------------------------------------------

      CLEAR lv_item_json.

      lv_item_json =
        '{' &&
        '"num":' && |{ lv_item_no }| && ',' &&
        '"itm_det":{' &&
          '"desc":"' && lv_material && '",' &&
          '"typ":"' && lv_item_typ && '",' &&
          '"uqc":"' && lv_unit && '",' &&
          '"hsn_sc":"' && lv_hsn && '",' &&
          '"t_id":"' && lv_t_id && '",' &&
          '"qty":' && lv_qty && ',' &&
          '"rt":' && lv_rate && ',' &&
          '"txval":' && lv_taxable && ',' &&
          '"camt":' && lv_cgst && ',' &&
          '"samt":' && lv_sgst && ',' &&
          '"iamt":' && lv_igst && ',' &&
          '"csamt":0' &&
        '},' &&
        '"itc":{' &&
          '"elg":"",' &&
          '"ad_refnum":"",' &&
          '"tx_s":' && lv_sgst && ',' &&
          '"tx_c":' && lv_cgst && ',' &&
          '"tx_i":' && lv_igst && ',' &&
          '"tx_cs":0' &&
        '}' &&
        '}'.

      IF lv_items_json IS NOT INITIAL.
        lv_items_json = lv_items_json && ','.
      ENDIF.

      lv_items_json = lv_items_json && lv_item_json.

    ENDLOOP.

    "------------------------------------------------------------
    " Build invoice / note object
    "------------------------------------------------------------

    IF lv_section_tag = 'cdn' OR lv_section_tag = 'cdnur'.

      IF ls_header-accountingdocumenttype = 'KG'
         OR ls_header-totalamount < 0.
        lv_ntty = 'C'.
      ELSE.
        lv_ntty = 'D'.
      ENDIF.

      lv_invoice_json =
        '{' &&
          '"ntty":"' && lv_ntty && '",' &&
          '"nt_num":"' && lv_invoice_no && '",' &&
          '"nt_dt":"' && lv_invoice_date && '",' &&
          '"rsn":"",' &&
          '"p_gst":"N",' &&
          '"inum":"' && lv_invoice_no && '",' &&
          '"idt":"' && lv_invoice_date && '",' &&
          '"pos":"' && lv_pos && '",' &&
          '"plant":"' && lv_plant && '",' &&
          '"val":' && lv_invoice_val && ',' &&
          '"inv_typ":"' && lv_invoice_type && '",' &&
          '"rchrg":"' && lv_reverse && '",' &&
          '"sply_ty":"' && lv_supply_type && '",' &&
          '"itms":[' && lv_items_json && ']' &&
        '}'.

    ELSE.

      lv_invoice_json =
        '{' &&
          '"inum":"' && lv_invoice_no && '",' &&
          '"idt":"' && lv_invoice_date && '",' &&
          '"val":' && lv_invoice_val && ',' &&
          '"pos":"' && lv_pos && '",' &&
          '"rchrg":"' && lv_reverse && '",' &&
          '"inv_typ":"' && lv_invoice_type && '",' &&
          '"plant":"' && lv_plant && '",' &&
          '"sply_ty":"' && lv_supply_type && '",' &&
          '"itms":[' && lv_items_json && ']' &&
        '}'.

    ENDIF.

    "------------------------------------------------------------
    " Section wrapper (b2b / b2bur / cdn / cdnur)
    "------------------------------------------------------------

    lv_section_json =
      '"' && lv_section_tag && '":[' &&
        '{' &&
          '"ctin":"' && lv_ctin && '",' &&
          '"inv":[' && lv_invoice_json && ']' &&
        '}' &&
      ']'.

    "------------------------------------------------------------
    " Final JSON
    "------------------------------------------------------------

    rv_json =
      '{' &&
        '"gstin":"' && lv_receiver && '",' &&
        '"fp":"' && lv_fp && '",' &&
        lv_section_json &&
      '}'.

  ENDMETHOD.
ENDCLASS.

