CLASS zlep_cl_gstr2_sc DEFINITION
  PUBLIC
  FINAL
  CREATE PUBLIC.

  PUBLIC SECTION.

    INTERFACES if_oo_adt_classrun.
    INTERFACES if_apj_rt_run.

  PRIVATE SECTION.

    TYPES:
      BEGIN OF ty_error_detail,
        t_id         TYPE string,
        column       TYPE string,
        ctin         TYPE string,
        section      TYPE string,
        inum         TYPE string,
        invoicenum   TYPE string,
        errorcode    TYPE string,
        errormessage TYPE string,
        error        TYPE string,
      END OF ty_error_detail,

      tt_error_details TYPE STANDARD TABLE OF ty_error_detail
        WITH EMPTY KEY.

    TYPES:
      BEGIN OF ty_api_data,
        ref_id    TYPE string,
        file_name TYPE string,
        desc      TYPE string,
      END OF ty_api_data.

    TYPES:
      BEGIN OF ty_api_response,
        data         TYPE ty_api_data,
        errordetails TYPE tt_error_details,
        infodtls     TYPE string,
        status       TYPE string,
        file_txn_id  TYPE string,
        status_code  TYPE string,
      END OF ty_api_response.

    TYPES:
      BEGIN OF ty_document,
        companycode        TYPE zlep_gstr2_h-companycode,
        fiscalyear         TYPE zlep_gstr2_h-fiscalyear,
        accountingdocument TYPE zlep_gstr2_h-accountingdocument,
        receiver_gstin     TYPE zlep_gstr2_h-receiver_gstin,
        supplier_gstr      TYPE zlep_gstr2_h-supplier_gstr,
        fp                 TYPE zlep_gstr2_h-fp,
        doc_type           TYPE zlep_gstr2_h-type,
      END OF ty_document.

    TYPES tt_documents TYPE STANDARD TABLE OF ty_document
      WITH EMPTY KEY.

    TYPES:
      BEGIN OF ty_invoice_json,
        companycode        TYPE zlep_gstr2_h-companycode,
        fiscalyear         TYPE zlep_gstr2_h-fiscalyear,
        accountingdocument TYPE zlep_gstr2_h-accountingdocument,
        receiver_gstin     TYPE zlep_gstr2_h-receiver_gstin,
        ctin               TYPE string,
        section            TYPE string,
        invoicenum         TYPE string,
        invoice_json       TYPE string,
      END OF ty_invoice_json.

    TYPES tt_invoice_json TYPE STANDARD TABLE OF ty_invoice_json
      WITH EMPTY KEY.

    METHODS run_scheduler
      RETURNING VALUE(rv_processed) TYPE i.

    METHODS process_batch
      IMPORTING
        it_batch TYPE tt_documents.

    METHODS build_section_json
      IMPORTING
        iv_section     TYPE string
        iv_tag         TYPE string
        it_invoices    TYPE tt_invoice_json
      RETURNING
        VALUE(rv_json) TYPE string.

    METHODS escape_json
      IMPORTING
        iv_value        TYPE string
      RETURNING
        VALUE(rv_value) TYPE string.

    METHODS persist_result
      IMPORTING
        iv_companycode        TYPE zlep_gstr2_h-companycode
        iv_fiscalyear         TYPE zlep_gstr2_h-fiscalyear
        iv_accountingdocument TYPE zlep_gstr2_h-accountingdocument
        iv_status             TYPE string
        iv_file_txn_id        TYPE string
        iv_status_code        TYPE string
        iv_error_message      TYPE string.

ENDCLASS.



CLASS zlep_cl_gstr2_sc IMPLEMENTATION.


  METHOD if_oo_adt_classrun~main.

    DATA(lv_processed) = run_scheduler( ).

    out->write(
      |GSTR2 scheduler completed. Documents selected: { lv_processed }|
    ).

  ENDMETHOD.


  METHOD if_apj_rt_run~execute.

    DATA(lv_processed) = run_scheduler( ).

  ENDMETHOD.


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


  METHOD run_scheduler.

    DATA:
      lv_current_month_first  TYPE d,
      lv_previous_month_last  TYPE d,
      lv_previous_month_first TYPE d.

    DATA:
      lt_documents TYPE tt_documents,
      lt_batch     TYPE tt_documents.

    DATA:
      lv_batch_receiver TYPE zlep_gstr2_h-receiver_gstin,
      lv_batch_fp       TYPE zlep_gstr2_h-fp,
      lv_batch_count    TYPE i.

    DATA:
      lt_successful TYPE STANDARD TABLE OF zlep_gstr2_resp
        WITH EMPTY KEY.

    "------------------------------------------------------------
    " Calculate previous month date range (same as ZLEP_CL_GSTR1_SC)
    "------------------------------------------------------------

    lv_current_month_first  = sy-datum(6) && '01'.
    lv_previous_month_last  = lv_current_month_first - 1.
    lv_previous_month_first = lv_previous_month_last(6) && '01'.

    "------------------------------------------------------------
    " Select previous month GSTR2 documents
    "------------------------------------------------------------

    SELECT
      companycode,
      fiscalyear,
      accountingdocument,
      receiver_gstin,
      supplier_gstr,
      fp,
      type AS doc_type
      FROM zlep_gstr2_h
*      WHERE postingdate >= @lv_previous_month_first
*        AND postingdate <  @lv_current_month_first
        WHERE postingdate <  @lv_current_month_first
      INTO TABLE @lt_documents.

    IF lt_documents IS INITIAL.
      RETURN.
    ENDIF.

    "------------------------------------------------------------
    " Read already successful documents
    "------------------------------------------------------------

    SELECT *
      FROM zlep_gstr2_resp
      WHERE gstr2_status = 'S'
      INTO TABLE @lt_successful.

    SORT lt_successful BY
      companycode
      fiscalyear
      accountingdocument.

    "------------------------------------------------------------
    " Remove already successful documents.
    " Failed (E) and pending (P) documents will be processed.
    "------------------------------------------------------------

    LOOP AT lt_documents INTO DATA(ls_document).

      READ TABLE lt_successful
        TRANSPORTING NO FIELDS
        WITH KEY
          companycode        = ls_document-companycode
          fiscalyear         = ls_document-fiscalyear
          accountingdocument = ls_document-accountingdocument
        BINARY SEARCH.

      IF sy-subrc = 0.
        DELETE lt_documents INDEX sy-tabix.
      ENDIF.

    ENDLOOP.

    IF lt_documents IS INITIAL.
      RETURN.
    ENDIF.

    "------------------------------------------------------------
    " Sort for grouping by Receiver GSTIN + Return Period (FP)
    "------------------------------------------------------------

    SORT lt_documents BY
      receiver_gstin
      fp
      doc_type
      supplier_gstr
      accountingdocument.

    CLEAR:
      lt_batch,
      lv_batch_receiver,
      lv_batch_fp,
      lv_batch_count.

    "------------------------------------------------------------
    " Create batches per (Receiver GSTIN, FP) combining all
    " sections (b2b, b2bur, cdn, cdnur) in one bulk payload
    "------------------------------------------------------------

    LOOP AT lt_documents INTO ls_document.

      IF lt_batch IS NOT INITIAL
         AND ( ls_document-receiver_gstin <> lv_batch_receiver
               OR ls_document-fp <> lv_batch_fp ).

        process_batch( it_batch = lt_batch ).

        CLEAR:
          lt_batch,
          lv_batch_count,
          lv_batch_receiver,
          lv_batch_fp.

      ENDIF.

      IF lt_batch IS INITIAL.
        lv_batch_receiver = ls_document-receiver_gstin.
        lv_batch_fp       = ls_document-fp.
      ENDIF.

      APPEND ls_document TO lt_batch.
      lv_batch_count = lv_batch_count + 1.

      "Maximum 1000 invoices in a single API request.
      IF lv_batch_count >= 1000.

        process_batch( it_batch = lt_batch ).

        CLEAR:
          lt_batch,
          lv_batch_count,
          lv_batch_receiver,
          lv_batch_fp.

      ENDIF.

    ENDLOOP.

    "------------------------------------------------------------
    " Process remaining batch
    "------------------------------------------------------------

    IF lt_batch IS NOT INITIAL.
      process_batch( it_batch = lt_batch ).
    ENDIF.

    rv_processed = lines( lt_documents ).

  ENDMETHOD.


  METHOD build_section_json.

    DATA:
      lt_sec_invoices TYPE tt_invoice_json,
      lv_ctin_groups  TYPE string,
      lv_inv_list     TYPE string,
      lv_curr_ctin    TYPE string,
      lv_has_ctin     TYPE abap_boolean.

    LOOP AT it_invoices INTO DATA(ls_inv)
      WHERE section = iv_section.
      APPEND ls_inv TO lt_sec_invoices.
    ENDLOOP.

    IF lt_sec_invoices IS INITIAL.
      RETURN.
    ENDIF.

    SORT lt_sec_invoices BY
      ctin
      accountingdocument.

    CLEAR:
      lv_ctin_groups,
      lv_inv_list,
      lv_curr_ctin,
      lv_has_ctin.

    LOOP AT lt_sec_invoices INTO ls_inv.

      IF lv_has_ctin = abap_true AND ls_inv-ctin <> lv_curr_ctin.

        IF lv_ctin_groups IS NOT INITIAL.
          lv_ctin_groups = lv_ctin_groups && ','.
        ENDIF.

        lv_ctin_groups =
          lv_ctin_groups &&
          '{"ctin":"' && escape_json( lv_curr_ctin ) && '","inv":[' &&
          lv_inv_list && ']}'.

        CLEAR lv_inv_list.

      ENDIF.

      lv_curr_ctin = ls_inv-ctin.
      lv_has_ctin  = abap_true.

      IF lv_inv_list IS NOT INITIAL.
        lv_inv_list = lv_inv_list && ','.
      ENDIF.

      lv_inv_list = lv_inv_list && ls_inv-invoice_json.

    ENDLOOP.

    IF lv_has_ctin = abap_true.

      IF lv_ctin_groups IS NOT INITIAL.
        lv_ctin_groups = lv_ctin_groups && ','.
      ENDIF.

      lv_ctin_groups =
        lv_ctin_groups &&
        '{"ctin":"' && escape_json( lv_curr_ctin ) && '","inv":[' &&
        lv_inv_list && ']}'.

    ENDIF.

    rv_json = '"' && iv_tag && '":[' && lv_ctin_groups && ']'.

  ENDMETHOD.


  METHOD process_batch.

    DATA:
      lt_invoice_json TYPE tt_invoice_json,
      lv_single_json  TYPE string,
      lv_bulk_json    TYPE string,
      lv_sections     TYPE string,
      lv_sec_json     TYPE string,
      lv_invoice_obj  TYPE string,
      lv_response     TYPE string,
      lv_response_low TYPE string,
      lv_receiver     TYPE zlep_gstr2_h-receiver_gstin,
      lv_fp           TYPE zlep_gstr2_h-fp,
      lv_section      TYPE string,
      lv_ctin         TYPE string,
      lv_array_offset TYPE i,
      lv_object_start TYPE i,
      lv_object_len   TYPE i,
      lv_num_offset   TYPE i,
      lv_num_start    TYPE i,
      lv_num_end      TYPE i,
      lv_invoice_num  TYPE string,
      lv_file_txn_id  TYPE string,
      lv_api_status   TYPE string,
      lv_status       TYPE string,
      lv_status_code  TYPE string,
      lv_error        TYPE string,
      lv_parse_ok     TYPE abap_boolean,
      ls_api_resp     TYPE ty_api_response.

    DATA(lo_json) = NEW zlep_cl_gstr2_json( ).

    IF it_batch IS INITIAL.
      RETURN.
    ENDIF.

    READ TABLE it_batch INDEX 1 INTO DATA(ls_first_document).
    IF sy-subrc <> 0.
      RETURN.
    ENDIF.

    lv_receiver = ls_first_document-receiver_gstin.
    lv_fp       = ls_first_document-fp.

    IF lv_receiver IS INITIAL.

      LOOP AT it_batch INTO DATA(ls_missing_receiver).

        persist_result(
          iv_companycode        = ls_missing_receiver-companycode
          iv_fiscalyear         = ls_missing_receiver-fiscalyear
          iv_accountingdocument = ls_missing_receiver-accountingdocument
          iv_status             = 'E'
          iv_file_txn_id        = ''
          iv_status_code        = '0'
          iv_error_message      = 'Receiver GSTIN is blank'
        ).

      ENDLOOP.

      RETURN.

    ENDIF.

    CLEAR:
      lt_invoice_json,
      lv_bulk_json,
      lv_sections.

    "------------------------------------------------------------
    " Generate individual JSON for each accounting document and
    " extract its invoice/note object for multi-section merging
    "------------------------------------------------------------

    LOOP AT it_batch INTO DATA(ls_document).

      CLEAR:
        lv_single_json,
        lv_invoice_num,
        lv_invoice_obj,
        lv_array_offset,
        lv_object_start,
        lv_object_len,
        lv_section,
        lv_ctin.

      lv_section = to_upper( CONV string( ls_document-doc_type ) ).

      IF lv_section <> 'B2B'
         AND lv_section <> 'B2BUR'
         AND lv_section <> 'CDN'
         AND lv_section <> 'CDNUR'.

        persist_result(
          iv_companycode        = ls_document-companycode
          iv_fiscalyear         = ls_document-fiscalyear
          iv_accountingdocument = ls_document-accountingdocument
          iv_status             = 'E'
          iv_file_txn_id        = ''
          iv_status_code        = '0'
          iv_error_message      = |Unsupported GSTR2 TYPE: { lv_section }|
        ).

        CONTINUE.

      ENDIF.

      TRY.

          lv_single_json = lo_json->gen_json(
            iv_companycode        = ls_document-companycode
            iv_fiscalyear         = ls_document-fiscalyear
            iv_accountingdocument = ls_document-accountingdocument
          ).

        CATCH cx_root INTO DATA(lx_json).

          persist_result(
            iv_companycode        = ls_document-companycode
            iv_fiscalyear         = ls_document-fiscalyear
            iv_accountingdocument = ls_document-accountingdocument
            iv_status             = 'E'
            iv_file_txn_id        = ''
            iv_status_code        = '0'
            iv_error_message      = lx_json->get_text( )
          ).

          CONTINUE.

      ENDTRY.

      IF lv_single_json IS INITIAL.

        persist_result(
          iv_companycode        = ls_document-companycode
          iv_fiscalyear         = ls_document-fiscalyear
          iv_accountingdocument = ls_document-accountingdocument
          iv_status             = 'E'
          iv_file_txn_id        = ''
          iv_status_code        = '0'
          iv_error_message      = 'JSON generation returned empty data'
        ).

        CONTINUE.

      ENDIF.

      "----------------------------------------------------------
      " Extract invoice/note number for error matching
      "----------------------------------------------------------

      FIND FIRST OCCURRENCE OF '"inum":"'
        IN lv_single_json
        MATCH OFFSET lv_num_offset.

      IF sy-subrc = 0.
        lv_num_start = lv_num_offset + 8.

        FIND FIRST OCCURRENCE OF '"'
          IN lv_single_json+lv_num_start
          MATCH OFFSET lv_num_end.

        IF sy-subrc = 0 AND lv_num_end > 0.
          lv_invoice_num = lv_single_json+lv_num_start(lv_num_end).
        ENDIF.
      ENDIF.

      "----------------------------------------------------------
      " Locate "inv":[ array (common wrapper for b2b/b2bur/cdn/cdnur)
      "----------------------------------------------------------

      FIND FIRST OCCURRENCE OF '"inv":['
        IN lv_single_json
        MATCH OFFSET lv_array_offset.

      IF sy-subrc <> 0.

        persist_result(
          iv_companycode        = ls_document-companycode
          iv_fiscalyear         = ls_document-fiscalyear
          iv_accountingdocument = ls_document-accountingdocument
          iv_status             = 'E'
          iv_file_txn_id        = ''
          iv_status_code        = '0'
          iv_error_message      = |JSON does not contain the { lv_section } inv array|
        ).

        CONTINUE.

      ENDIF.

      "Strip leading prefix up to '"inv":[' (7 chars) and trailing ']}]}' (4 chars)
      lv_object_start = lv_array_offset + 7.
      lv_object_len   = strlen( lv_single_json ) - lv_object_start - 4.

      IF lv_object_len <= 0.

        persist_result(
          iv_companycode        = ls_document-companycode
          iv_fiscalyear         = ls_document-fiscalyear
          iv_accountingdocument = ls_document-accountingdocument
          iv_status             = 'E'
          iv_file_txn_id        = ''
          iv_status_code        = '0'
          iv_error_message      = 'Unable to extract invoice object from JSON'
        ).

        CONTINUE.

      ENDIF.

      lv_invoice_obj = lv_single_json+lv_object_start(lv_object_len).

      "Registered sections (B2B/CDN) group by supplier GSTIN; unregistered (B2BUR/CDNUR) use empty ctin
      IF ( lv_section = 'B2B' OR lv_section = 'CDN' )
         AND ls_document-supplier_gstr IS NOT INITIAL
         AND ls_document-supplier_gstr <> 'URP'.
        lv_ctin = CONV string( ls_document-supplier_gstr ).
      ELSE.
        lv_ctin = ''.
      ENDIF.

      APPEND VALUE #(
        companycode        = ls_document-companycode
        fiscalyear         = ls_document-fiscalyear
        accountingdocument = ls_document-accountingdocument
        receiver_gstin     = ls_document-receiver_gstin
        ctin               = lv_ctin
        section            = lv_section
        invoicenum         = lv_invoice_num
        invoice_json       = lv_invoice_obj
      ) TO lt_invoice_json.

    ENDLOOP.

    IF lt_invoice_json IS INITIAL.
      RETURN.
    ENDIF.

    "------------------------------------------------------------
    " Construct combined bulk JSON with b2b, b2bur, cdn, cdnur tags
    "------------------------------------------------------------

    lv_sec_json = build_section_json(
      iv_section  = 'B2B'
      iv_tag      = 'b2b'
      it_invoices = lt_invoice_json
    ).
    IF lv_sec_json IS NOT INITIAL.
      lv_sections = lv_sec_json.
    ENDIF.

    lv_sec_json = build_section_json(
      iv_section  = 'B2BUR'
      iv_tag      = 'b2bur'
      it_invoices = lt_invoice_json
    ).
    IF lv_sec_json IS NOT INITIAL.
      IF lv_sections IS NOT INITIAL.
        lv_sections = lv_sections && ','.
      ENDIF.
      lv_sections = lv_sections && lv_sec_json.
    ENDIF.

    lv_sec_json = build_section_json(
      iv_section  = 'CDN'
      iv_tag      = 'cdn'
      it_invoices = lt_invoice_json
    ).
    IF lv_sec_json IS NOT INITIAL.
      IF lv_sections IS NOT INITIAL.
        lv_sections = lv_sections && ','.
      ENDIF.
      lv_sections = lv_sections && lv_sec_json.
    ENDIF.

    lv_sec_json = build_section_json(
      iv_section  = 'CDNUR'
      iv_tag      = 'cdnur'
      it_invoices = lt_invoice_json
    ).
    IF lv_sec_json IS NOT INITIAL.
      IF lv_sections IS NOT INITIAL.
        lv_sections = lv_sections && ','.
      ENDIF.
      lv_sections = lv_sections && lv_sec_json.
    ENDIF.

    lv_bulk_json =
      '{' &&
        '"gstin":"' && escape_json( CONV string( lv_receiver ) ) && '",' &&
        '"fp":"' && escape_json( CONV string( lv_fp ) ) && '",' &&
        lv_sections &&
      '}'.

    "------------------------------------------------------------
    " Post bulk request to Go4GST
    " (URL code '15' reserved for GSTR-2 Import in ZLEP_CL_POST)
    "------------------------------------------------------------

    TRY.

        DATA(lo_post) = NEW zlep_cl_post( ).

        lv_response = lo_post->post_json(
          lv_gstin = lv_receiver
          lv_url   = '15'
          lv_json  = lv_bulk_json
        ).

      CATCH cx_root INTO DATA(lx_post).

        lv_response = lx_post->get_text( ).

    ENDTRY.

    "------------------------------------------------------------
    " Deserialize API response
    "------------------------------------------------------------

    CLEAR:
      ls_api_resp,
      lv_parse_ok,
      lv_file_txn_id,
      lv_api_status.

    IF lv_response IS NOT INITIAL.

      lv_response_low = to_lower( lv_response ).

      IF lv_response_low CP '*<html*'
         OR lv_response_low CP '*<!doctype*'
         OR lv_response_low CP '*exception*'.

        CLEAR lv_parse_ok.

      ELSE.

        TRY.

            /ui2/cl_json=>deserialize(
              EXPORTING
                json = lv_response
              CHANGING
                data = ls_api_resp
            ).

            lv_parse_ok = abap_true.

          CATCH cx_root.

            CLEAR:
              ls_api_resp,
              lv_parse_ok.

        ENDTRY.

      ENDIF.

    ENDIF.

    lv_file_txn_id = ls_api_resp-data-file_name.
    IF lv_file_txn_id IS INITIAL.
      lv_file_txn_id = ls_api_resp-data-ref_id.
    ENDIF.
    IF lv_file_txn_id IS INITIAL.
      lv_file_txn_id = ls_api_resp-file_txn_id.
    ENDIF.

    lv_api_status = ls_api_resp-status.
    IF lv_api_status IS INITIAL.
      lv_api_status = ls_api_resp-status_code.
    ENDIF.

    "------------------------------------------------------------
    " Map API response to individual documents
    "------------------------------------------------------------

    LOOP AT lt_invoice_json INTO DATA(ls_invoice).

      CLEAR:
        lv_status,
        lv_status_code,
        lv_error.

      IF lv_response IS INITIAL.

        lv_status      = 'E'.
        lv_status_code = '0'.
        lv_error       = 'Go4GST returned an empty response'.

      ELSEIF lv_response_low CP '*<html*'
          OR lv_response_low CP '*<!doctype*'
          OR lv_response_low CP '*exception*'.

        lv_status      = 'E'.
        lv_status_code = '0'.
        lv_error       = lv_response.

      ELSEIF lv_parse_ok <> abap_true.

        lv_status      = 'E'.
        lv_status_code = '0'.
        lv_error       = 'Unable to deserialize Go4GST response'.

      ELSE.

        DATA(lv_error_found) = abap_false.

        LOOP AT ls_api_resp-errordetails INTO DATA(ls_error_detail).

          DATA(lv_error_section) = to_upper( ls_error_detail-section ).
          DATA(lv_err_inum) = COND string(
            WHEN ls_error_detail-inum IS NOT INITIAL THEN ls_error_detail-inum
            ELSE ls_error_detail-invoicenum
          ).
          DATA(lv_err_text) = COND string(
            WHEN ls_error_detail-error IS NOT INITIAL THEN ls_error_detail-error
            WHEN ls_error_detail-errorcode IS NOT INITIAL
              THEN |{ ls_error_detail-errorcode }: { ls_error_detail-errormessage }|
            ELSE ls_error_detail-errormessage
          ).

          IF ls_error_detail-t_id IS NOT INITIAL
             AND ls_error_detail-t_id = CONV string( ls_invoice-accountingdocument ).

            lv_error_found = abap_true.
            lv_error       = lv_err_text.
            EXIT.

          ELSEIF lv_err_inum IS NOT INITIAL
             AND lv_err_inum = ls_invoice-invoicenum
             AND ( lv_error_section IS INITIAL
                   OR lv_error_section = ls_invoice-section ).

            lv_error_found = abap_true.
            lv_error       = lv_err_text.
            EXIT.

          ENDIF.

        ENDLOOP.

        IF lv_error_found = abap_true.

          lv_status      = 'E'.
          lv_status_code = '0'.

          IF lv_error IS INITIAL.
            lv_error = 'Invoice rejected by Go4GST'.
          ENDIF.

        ELSEIF lv_api_status = '1'.

          lv_status      = 'S'.
          lv_status_code = '1'.
          CLEAR lv_error.

        ELSEIF lv_api_status = '0'
           AND ls_api_resp-errordetails IS NOT INITIAL.

          "Partial success: documents not listed in errordetails succeeded.
          lv_status      = 'S'.
          lv_status_code = '1'.
          CLEAR lv_error.

        ELSE.

          lv_status      = 'E'.
          lv_status_code = '0'.

          IF ls_api_resp-infodtls IS NOT INITIAL.
            lv_error = ls_api_resp-infodtls.
          ELSE.
            lv_error = 'Go4GST returned an unsuccessful or unrecognized status'.
          ENDIF.

        ENDIF.

      ENDIF.

      persist_result(
        iv_companycode        = ls_invoice-companycode
        iv_fiscalyear         = ls_invoice-fiscalyear
        iv_accountingdocument = ls_invoice-accountingdocument
        iv_status             = lv_status
        iv_file_txn_id        = lv_file_txn_id
        iv_status_code        = lv_status_code
        iv_error_message      = lv_error
      ).

    ENDLOOP.

  ENDMETHOD.


  METHOD persist_result.

    DATA lv_existing TYPE zlep_gstr2_resp-accountingdocument.

    SELECT SINGLE accountingdocument
      FROM zlep_gstr2_resp
      WHERE companycode        = @iv_companycode
        AND fiscalyear         = @iv_fiscalyear
        AND accountingdocument = @iv_accountingdocument
      INTO @lv_existing.

    IF sy-subrc = 0.

      MODIFY ENTITIES OF zlep_i_gstr2_resp
        ENTITY zlep_i_gstr2_resp
        UPDATE FIELDS (
          gstr2status
          filetxnid
          statuscode
          errormessage
        )
        WITH VALUE #(
          (
            %key-companycode        = iv_companycode
            %key-fiscalyear         = iv_fiscalyear
            %key-accountingdocument = iv_accountingdocument
            gstr2status             = iv_status
            filetxnid               = iv_file_txn_id
            statuscode              = iv_status_code
            errormessage            = iv_error_message
          )
        )
        FAILED DATA(lt_update_failed)
        REPORTED DATA(lt_update_reported).

    ELSE.

      MODIFY ENTITIES OF zlep_i_gstr2_resp
        ENTITY zlep_i_gstr2_resp
        CREATE FIELDS (
          companycode
          fiscalyear
          accountingdocument
          gstr2status
          filetxnid
          statuscode
          errormessage
        )
        WITH VALUE #(
          (
            %cid               = 'GSTR2_RESPONSE'
            companycode        = iv_companycode
            fiscalyear         = iv_fiscalyear
            accountingdocument = iv_accountingdocument
            gstr2status        = iv_status
            filetxnid          = iv_file_txn_id
            statuscode         = iv_status_code
            errormessage       = iv_error_message
          )
        )
        FAILED DATA(lt_create_failed)
        REPORTED DATA(lt_create_reported).

    ENDIF.

    COMMIT ENTITIES
      RESPONSE OF zlep_i_gstr2_resp
      FAILED DATA(lt_commit_failed)
      REPORTED DATA(lt_commit_reported).

  ENDMETHOD.

ENDCLASS.

