CLASS zlep_cl_gstr2a DEFINITION
  PUBLIC
  FINAL
  CREATE PUBLIC.

  PUBLIC SECTION.
    INTERFACES :
      if_oo_adt_classrun,
      if_apj_rt_run,
      if_apj_dt_defaults.

    TYPES ty_t_header TYPE STANDARD TABLE OF zlep_gstr2_h
          WITH EMPTY KEY.

    METHODS get_data
      RETURNING VALUE(rt_data) TYPE ty_t_header.

    METHODS get_gstr2_data
      IMPORTING iv_header     TYPE ty_t_header
      RETURNING VALUE(rv_msg) TYPE string.

    METHODS send_data.

  PRIVATE SECTION.

ENDCLASS.



CLASS ZLEP_CL_GSTR2A IMPLEMENTATION.


  METHOD if_apj_dt_defaults~fill_attribute_defaults.
  ENDMETHOD.


  METHOD if_apj_rt_run~execute.
  ENDMETHOD.


  METHOD if_oo_adt_classrun~main.
    send_data( ).
  ENDMETHOD.


  METHOD get_data.
    SELECT *
    FROM zlep_gstr2_h
    WHERE gstra_status = 'P'
    INTO TABLE @rt_data.
  ENDMETHOD.


  METHOD send_data.
    DATA(rt_data) = get_data( ).
    IF rt_data IS NOT INITIAL.
      get_gstr2_data( iv_header = rt_data ).
    ELSE.
      RETURN.
    ENDIF.
  ENDMETHOD.


  METHOD get_gstr2_data.

    TYPES:
      BEGIN OF ty_item_det,
        samt  TYPE string,
        csamt TYPE string,
        txval TYPE string,
        irt   TYPE string,
        srt   TYPE string,
        crt   TYPE string,
        camt  TYPE string,
        iamt  TYPE string,
      END OF ty_item_det.

    TYPES:
      BEGIN OF ty_item,
        num     TYPE string,
        itm_det TYPE ty_item_det,
      END OF ty_item.

    TYPES ty_items TYPE STANDARD TABLE OF ty_item
      WITH EMPTY KEY.

    TYPES:
      BEGIN OF ty_document_total,
        val   TYPE string,
        samt  TYPE string,
        csamt TYPE string,
        txval TYPE string,
        camt  TYPE string,
        iamt  TYPE string,
      END OF ty_document_total.

    TYPES:
      BEGIN OF ty_inv,
        val               TYPE string,
        itms              TYPE ty_items,
        itcavl            TYPE string,
        irn               TYPE string,
        atyp              TYPE string,
        dtcancel          TYPE string,
        section           TYPE string,
        fp                TYPE string,
        irngendate        TYPE string,
        rsn               TYPE string,
        inum              TYPE string,
        source            TYPE string,
        gstr2a_fetch_date TYPE string,
        cfs               TYPE string,
        inv_typ           TYPE string,
        document_total    TYPE ty_document_total,
        srctyp            TYPE string,
        pos               TYPE string,
        idt               TYPE string,
        rchrg             TYPE string,
        fldtr1            TYPE string,
        cfs3b             TYPE string,
        flprdr1           TYPE string,
      END OF ty_inv.

    TYPES ty_inv_tab TYPE STANDARD TABLE OF ty_inv
      WITH EMPTY KEY.

    TYPES:
      BEGIN OF ty_data,
        inv       TYPE ty_inv_tab,
        ctin_name TYPE string,
        ctin      TYPE string,
        gstin     TYPE string,
        sections  TYPE string,
      END OF ty_data.

    TYPES:
      BEGIN OF ty_info_dtls,
        inum_all TYPE string,
      END OF ty_info_dtls.

    TYPES:
      BEGIN OF ty_json,
        status       TYPE string,
        data         TYPE ty_data,
        errordetails TYPE string,
        infodtls     TYPE ty_info_dtls,
      END OF ty_json.

    DATA:
      ls_json TYPE ty_json.

    DATA: lv_today       TYPE c LENGTH 10,
          lv_baseurl     TYPE string,
          lv_gstin       TYPE c LENGTH 15,
          lt_create_head TYPE TABLE FOR CREATE zlep_i_gstr2a_h,
          lt_create_item TYPE TABLE FOR CREATE zlep_i_gstr2a_i,
          lt_header      TYPE ty_t_header.

*    lv_today = cl_abap_context_info=>get_system_date( ).
*    lv_today = |{ lv_today+4(2) }{ lv_today(4) }|.

*    IF iv_header IS INITIAL.
*      SELECT *
*      FROM zlep_gstr2_h
*      WHERE fp = @lv_today
*      INTO TABLE @lt_header.
*    ELSE.
*      lt_header = iv_header.
*    ENDIF.

    LOOP AT iv_header INTO DATA(ls_header).

      DATA(lv_idt) = |{ ls_header-documentdate+6(2) }-| && |{ ls_header-documentdate+4(2) }-| && |{ ls_header-documentdate+0(4) }|.

      "============================================================
      " Create API object and Call
      "============================================================

      DATA(lo_get) = NEW zlep_post_gstr2( ).

      DATA(lv_supplier_invoice) = CONV string( ls_header-supplier_invoice ).
      DATA(lv_supplier_gstr)    = CONV string( ls_header-supplier_gstr ).
      DATA(lv_receiver_gstin)   = |{ ls_header-receiver_gstin }|.
      DATA(lv_fp)               = |{ ls_header-fp }|.

      DATA(lv_json) = lo_get->get_gstr2(
                                         iv_url                  = '1'
                                         iv_inum                 = lv_supplier_invoice
                                         iv_ctin                 = lv_supplier_gstr
                                         iv_section              = 'B2B'
                                         iv_gstin                = lv_receiver_gstin
                                         iv_type                 = '2A'
                                         iv_idt                  = lv_idt
                                         iv_ret_period           = lv_fp
                                         iv_invoice_subtype_code = 'INV'
                                       ).

      IF lv_json IS NOT INITIAL.
        CLEAR ls_json.

        TRY.
            /ui2/cl_json=>deserialize(
                                       EXPORTING
                                         json = lv_json
                                       CHANGING
                                         data = ls_json
                                     ).

          CATCH cx_root INTO DATA(lx_error).
            RETURN.
        ENDTRY.

        rv_msg = '0'.

        LOOP AT ls_json-data-inv ASSIGNING FIELD-SYMBOL(<fs_header>).

          rv_msg = '1'.

          SELECT SINGLE invno
          FROM zlep_i_gstr2a_h
          WHERE invno = @<fs_header>-inum
          INTO @DATA(ls_inv).

          CASE ls_inv.

            WHEN ''.
              CLEAR lt_create_head.

              "======================================================
              " Create Header Record
              "======================================================
              APPEND VALUE #(
                              %cid            = |HDR_{ <fs_header>-inum }|
                              invno           = <fs_header>-inum
                              invcatagory     = ls_json-data-sections
                              plantgstin      = ls_json-data-gstin
                              suppgstin       = ls_json-data-ctin
                              suppname        = ls_json-data-ctin_name
                              filingperiod    = <fs_header>-flprdr1
                              cfs3b           = <fs_header>-cfs3b
                              filingdate      = <fs_header>-fldtr1
                              reversechrg     = <fs_header>-rchrg
                              invdata         = <fs_header>-idt
                              plantregion     = <fs_header>-pos
                              sourcetype      = <fs_header>-srctyp
                              igstamt         = <fs_header>-document_total-iamt
                              cgstamt         = <fs_header>-document_total-camt
                              sgstamt         = <fs_header>-document_total-samt
                              cessamt         = <fs_header>-document_total-csamt
                              taxableamt      = <fs_header>-document_total-txval
                              invamt          = <fs_header>-document_total-val
                              invtyp          = <fs_header>-inv_typ
                              cfs             = <fs_header>-cfs
                              gstr2afetchdate = <fs_header>-gstr2a_fetch_date
                              source          = <fs_header>-source
                              inum            = <fs_header>-inum
                              reason          = <fs_header>-rsn
                              irngendate      = <fs_header>-irngendate
                              filiingprd      = <fs_header>-fp
                              sections        = <fs_header>-section
                              canceldate      = <fs_header>-dtcancel
                              atyp            = <fs_header>-atyp
                              irn             = <fs_header>-irn
                              itcavl          = <fs_header>-itcavl
                              invval          = <fs_header>-val
                              status          = ls_json-status
                            ) TO lt_create_head.

              MODIFY ENTITIES OF zlep_i_gstr2a_h
              ENTITY zlep_i_gstr2a_h
              CREATE FIELDS (
                              invno
                              invcatagory
                              plantgstin
                              suppgstin
                              suppname
                              filingperiod
                              cfs3b
                              filingdate
                              reversechrg
                              invdata
                              plantregion
                              sourcetype
                              igstamt
                              cgstamt
                              sgstamt
                              cessamt
                              taxableamt
                              invamt
                              invtyp
                              cfs
                              gstr2afetchdate
                              source
                              inum
                              reason
                              irngendate
                              filiingprd
                              sections
                              canceldate
                              atyp
                              irn
                              itcavl
                              invval
                              status
                            ) WITH lt_create_head.

              "======================================================
              " Create Item Record
              "======================================================
              LOOP AT <fs_header>-itms ASSIGNING FIELD-SYMBOL(<fs_item>).

                CLEAR lt_create_item.

                APPEND VALUE #(
                                %cid      = |ITM_{ <fs_item>-num }|
                                invno     = <fs_header>-inum
                                invitemno = <fs_item>-num
                                samt      = <fs_item>-itm_det-samt
                                camt      = <fs_item>-itm_det-camt
                                iamt      = <fs_item>-itm_det-iamt
                                csamt     = <fs_item>-itm_det-csamt
                                srt       = <fs_item>-itm_det-srt
                                crt       = <fs_item>-itm_det-crt
                                irt       = <fs_item>-itm_det-irt
                                txval     = <fs_item>-itm_det-txval
                              ) TO lt_create_item.

                MODIFY ENTITIES OF zlep_i_gstr2a_i
                ENTITY zlep_i_gstr2a_i
                CREATE FIELDS (
                                invno
                                invitemno
                                samt
                                camt
                                iamt
                                csamt
                                srt
                                crt
                                irt
                                txval
                              ) WITH lt_create_item.
              ENDLOOP.

            WHEN OTHERS.

              "======================================================
              " Modify Header Record
              "======================================================
              MODIFY ENTITIES OF zlep_i_gstr2a_h
              ENTITY zlep_i_gstr2a_h
              UPDATE FIELDS (
*                              invno
*                              plantgstin
*                              suppgstin
                              invcatagory
                              suppname
                              filingperiod
                              cfs3b
                              filingdate
                              reversechrg
                              invdata
                              plantregion
                              sourcetype
                              igstamt
                              cgstamt
                              sgstamt
                              cessamt
                              taxableamt
                              invamt
                              invtyp
                              cfs
                              gstr2afetchdate
                              source
                              inum
                              reason
                              irngendate
                              filiingprd
                              sections
                              canceldate
                              atyp
                              irn
                              itcavl
                              invval
                              status
                            )
              WITH VALUE #(
                            (
*                              %cid            = 'CREATE_1'
                              %key-invno      = <fs_header>-inum
                              %key-plantgstin = ls_json-data-gstin
                              %key-suppgstin  = ls_json-data-ctin
                              invcatagory     = ls_json-data-sections
                              suppname        = ls_json-data-ctin_name
                              filingperiod    = <fs_header>-flprdr1
                              cfs3b           = <fs_header>-cfs3b
                              filingdate      = <fs_header>-fldtr1
                              reversechrg     = <fs_header>-rchrg
                              invdata         = <fs_header>-idt
                              plantregion     = <fs_header>-pos
                              sourcetype      = <fs_header>-srctyp
                              igstamt         = <fs_header>-document_total-iamt
                              cgstamt         = <fs_header>-document_total-camt
                              sgstamt         = <fs_header>-document_total-samt
                              cessamt         = <fs_header>-document_total-csamt
                              taxableamt      = <fs_header>-document_total-txval
                              invamt          = <fs_header>-document_total-val
                              invtyp          = <fs_header>-inv_typ
                              cfs             = <fs_header>-cfs
                              gstr2afetchdate = <fs_header>-gstr2a_fetch_date
                              source          = <fs_header>-source
                              inum            = <fs_header>-inum
                              reason          = <fs_header>-rsn
                              irngendate      = <fs_header>-irngendate
                              filiingprd      = <fs_header>-fp
                              sections        = <fs_header>-section
                              canceldate      = <fs_header>-dtcancel
                              atyp            = <fs_header>-atyp
                              irn             = <fs_header>-irn
                              itcavl          = <fs_header>-itcavl
                              invval          = <fs_header>-val
                              status          = ls_json-status
                            )
                          ).

              "======================================================
              " Modify Item Record
              "======================================================
              LOOP AT <fs_header>-itms ASSIGNING FIELD-SYMBOL(<fs_item1>).

                CLEAR lt_create_item.

                MODIFY ENTITIES OF zlep_i_gstr2a_i
                ENTITY zlep_i_gstr2a_i
                UPDATE FIELDS (
                                samt
                                camt
                                iamt
                                csamt
                                srt
                                crt
                                irt
                                txval
                              )
                WITH VALUE #(
                              (
                                %key-invno     = <fs_header>-inum
                                %key-invitemno = <fs_item1>-num
                                samt           = <fs_item1>-itm_det-samt
                                camt           = <fs_item1>-itm_det-camt
                                iamt           = <fs_item1>-itm_det-iamt
                                csamt          = <fs_item1>-itm_det-csamt
                                srt            = <fs_item1>-itm_det-srt
                                crt            = <fs_item1>-itm_det-crt
                                irt            = <fs_item1>-itm_det-irt
                                txval          = <fs_item1>-itm_det-txval
                              )
                            ).
              ENDLOOP.

          ENDCASE.

        ENDLOOP.

      ENDIF.

    ENDLOOP.

  ENDMETHOD.
ENDCLASS.
