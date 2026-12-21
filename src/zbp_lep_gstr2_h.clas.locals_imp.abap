CLASS lhc_zlep_gstr2_h DEFINITION INHERITING FROM cl_abap_behavior_handler.
  PRIVATE SECTION.

    METHODS get_instance_authorizations FOR INSTANCE AUTHORIZATION
      keys REQUEST requested_authorizations FOR zlep_gstr2_h RESULT result.

    METHODS get_global_authorizations FOR GLOBAL AUTHORIZATION
      REQUEST requested_authorizations FOR zlep_gstr2_h RESULT result.

    METHODS get_instance_features FOR INSTANCE FEATURES
      keys REQUEST requested_features FOR zlep_gstr2_h RESULT result.

    METHODS get_2a FOR MODIFY
       keys FOR ACTION zlep_gstr2_h~get_2a.
    METHODS get_2b FOR MODIFY
       keys FOR ACTION zlep_gstr2_h~get_2b.
    METHODS push_gstr2 FOR MODIFY
       keys FOR ACTION zlep_gstr2_h~push_gstr2.

ENDCLASS.

CLASS lhc_zlep_gstr2_h IMPLEMENTATION.

  METHOD get_instance_authorizations.
  ENDMETHOD.

  METHOD get_global_authorizations.
  ENDMETHOD.

  METHOD get_instance_features.
  ENDMETHOD.

**********************************************************************
  METHOD get_2a.

    DATA : lv_msg TYPE c LENGTH 50.

    READ ENTITIES OF zlep_gstr2_h
    IN LOCAL MODE ENTITY zlep_gstr2_h
    ALL FIELDS WITH CORRESPONDING #( keys )
    RESULT DATA(lt_get_2a).

    "Convert RAP entity result to the internal table type
    DATA(lt_header) = CORRESPONDING zlep_cl_gstr2a=>ty_t_header( lt_get_2a ).

    IF lt_header IS NOT INITIAL.

      DATA(lo_get_2a) = NEW zlep_cl_gstr2a( ).
      DATA(lv_get_2a) = lo_get_2a->get_gstr2_data(
                                                   iv_header = lt_header
                                                 ).

      CASE lv_get_2a.
        WHEN '1'.
          lv_msg = 'GSTR-2A Data Fatched Successfully'.
        WHEN '0'.
          lv_msg = 'Invoice not found in return period'.
      ENDCASE.

      APPEND VALUE #(
                      %msg = new_message_with_text(
                                                    severity = if_abap_behv_message=>severity-success
                                                    text     = lv_msg"'Process Run Successfully'
                                                  )
                    ) TO reported-zlep_gstr2_h.
    ENDIF.

  ENDMETHOD.
**********************************************************************

**********************************************************************
  METHOD get_2b.

    DATA : lv_msg TYPE c LENGTH 50.

    READ ENTITIES OF zlep_gstr2_h
    IN LOCAL MODE ENTITY zlep_gstr2_h
    ALL FIELDS WITH CORRESPONDING #( keys )
    RESULT DATA(lt_get_2b).

    "Convert RAP entity result to the internal table type
    DATA(lt_header) = CORRESPONDING zlep_cl_gstr2b=>ty_t_header( lt_get_2b ).

    IF lt_header IS NOT INITIAL.

      DATA(lo_get_2b) = NEW zlep_cl_gstr2b( ).
      DATA(lv_get_2b) = lo_get_2b->get_gstr2_data(
                                                   iv_header = lt_header
                                                 ).

      CASE lv_get_2b.
        WHEN '1'.
          lv_msg = 'GSTR-2B Data Fatched Successfully'.
        WHEN '0'.
          lv_msg = 'Invoice not found in return period'.
      ENDCASE.


      APPEND VALUE #(
                      %msg = new_message_with_text(
                                                    severity = if_abap_behv_message=>severity-success
                                                    text     = lv_msg
                                                  )
                    ) TO reported-zlep_gstr2_h.
    ENDIF.

  ENDMETHOD.
**********************************************************************

  METHOD push_gstr2.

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

    DATA:
      ls_api_resp     TYPE ty_api_response,
      lv_json         TYPE string,
      lv_response     TYPE string,
      lv_response_low TYPE string,
      lv_parse_ok     TYPE abap_boolean,
      lv_api_status   TYPE string,
      lv_file_txn_id  TYPE string,
      lv_status       TYPE string,
      lv_status_code  TYPE string,
      lv_error        TYPE string,
      lv_existing     TYPE zlep_gstr2_resp-accountingdocument,
      lv_index        TYPE i.

    READ ENTITIES OF zlep_gstr2_h
      IN LOCAL MODE
      ENTITY zlep_gstr2_h
      ALL FIELDS WITH CORRESPONDING #( keys )
      RESULT DATA(lt_get_gstr2).

    DATA(lo_json) = NEW zlep_cl_gstr2_json( ).
    DATA(lo_post) = NEW zlep_cl_post( ).

    LOOP AT lt_get_gstr2 ASSIGNING FIELD-SYMBOL(<fs_get_gstr2>).

      lv_index = sy-tabix.

      CLEAR:
        ls_api_resp,
        lv_json,
        lv_response,
        lv_response_low,
        lv_parse_ok,
        lv_api_status,
        lv_file_txn_id,
        lv_status,
        lv_status_code,
        lv_error,
        lv_existing.

      IF <fs_get_gstr2>-receiver_gstin IS INITIAL.
        lv_status      = 'E'.
        lv_status_code = '0'.
        lv_error       = 'Receiver GSTIN is blank'.
      ELSE.

        TRY.
            lv_json = lo_json->gen_json(
              iv_companycode        = <fs_get_gstr2>-companycode
              iv_fiscalyear         = <fs_get_gstr2>-fiscalyear
              iv_accountingdocument = <fs_get_gstr2>-accountingdocument
            ).
          CATCH cx_root INTO DATA(lx_json).
            lv_status      = 'E'.
            lv_status_code = '0'.
            lv_error       = lx_json->get_text( ).
        ENDTRY.

        IF lv_status IS INITIAL AND lv_json IS INITIAL.
          lv_status      = 'E'.
          lv_status_code = '0'.
          lv_error       = 'JSON generation returned empty data'.
        ENDIF.

        IF lv_status IS INITIAL.

          TRY.
              lv_response = lo_post->post_json(
                lv_gstin = <fs_get_gstr2>-receiver_gstin
                lv_url   = '15'
                lv_json  = lv_json
              ).
            CATCH cx_root INTO DATA(lx_post).
              lv_response = lx_post->get_text( ).
          ENDTRY.

          IF lv_response IS INITIAL.
            lv_status      = 'E'.
            lv_status_code = '0'.
            lv_error       = 'Go4GST returned an empty response'.
          ELSE.

            lv_response_low = to_lower( lv_response ).

            IF lv_response_low CP '*<html*'
               OR lv_response_low CP '*<!doctype*'
               OR lv_response_low CP '*exception*'.
              lv_status      = 'E'.
              lv_status_code = '0'.
              lv_error       = lv_response.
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
                  CLEAR: ls_api_resp, lv_parse_ok.
              ENDTRY.

              IF lv_parse_ok <> abap_true.
                lv_status      = 'E'.
                lv_status_code = '0'.
                lv_error       = 'Unable to deserialize Go4GST response'.
              ELSE.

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

                IF ls_api_resp-errordetails IS NOT INITIAL.
                  READ TABLE ls_api_resp-errordetails INDEX 1 INTO DATA(ls_err).
                  lv_status      = 'E'.
                  lv_status_code = '0'.
                  lv_error = COND string(
                    WHEN ls_err-error IS NOT INITIAL THEN ls_err-error
                    WHEN ls_err-errorcode IS NOT INITIAL
                      THEN |{ ls_err-errorcode }: { ls_err-errormessage }|
                    WHEN ls_err-errormessage IS NOT INITIAL THEN ls_err-errormessage
                    ELSE 'Invoice rejected by Go4GST'
                  ).
                ELSEIF lv_api_status = '1'.
                  lv_status      = 'S'.
                  lv_status_code = '1'.
                  CLEAR lv_error.
                ELSE.
                  lv_status      = 'E'.
                  lv_status_code = '0'.
                  lv_error = COND string(
                    WHEN ls_api_resp-infodtls IS NOT INITIAL THEN ls_api_resp-infodtls
                    ELSE 'Go4GST returned an unsuccessful or unrecognized status'
                  ).
                ENDIF.

              ENDIF.

            ENDIF.

          ENDIF.

        ENDIF.

      ENDIF.

      "------------------------------------------------------------
      " Persist response into ZLEP_I_GSTR2_RESP (RAP auto-commits)
      "------------------------------------------------------------

      SELECT SINGLE accountingdocument
        FROM zlep_gstr2_resp
        WHERE companycode        = @<fs_get_gstr2>-companycode
          AND fiscalyear         = @<fs_get_gstr2>-fiscalyear
          AND accountingdocument = @<fs_get_gstr2>-accountingdocument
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
              %key-companycode        = <fs_get_gstr2>-companycode
              %key-fiscalyear         = <fs_get_gstr2>-fiscalyear
              %key-accountingdocument = <fs_get_gstr2>-accountingdocument
              gstr2status             = lv_status
              filetxnid               = lv_file_txn_id
              statuscode              = lv_status_code
              errormessage            = lv_error
            )
          )
          FAILED DATA(lt_upd_failed)
          REPORTED DATA(lt_upd_reported).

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
              %cid               = |GSTR2_RESP_{ lv_index }|
              companycode        = <fs_get_gstr2>-companycode
              fiscalyear         = <fs_get_gstr2>-fiscalyear
              accountingdocument = <fs_get_gstr2>-accountingdocument
              gstr2status        = lv_status
              filetxnid          = lv_file_txn_id
              statuscode         = lv_status_code
              errormessage       = lv_error
            )
          )
          FAILED DATA(lt_crt_failed)
          REPORTED DATA(lt_crt_reported).

      ENDIF.

      "------------------------------------------------------------
      " Report status message to Fiori UI
      "------------------------------------------------------------

      IF lv_status = 'S'.
        APPEND VALUE #(
          %tky = <fs_get_gstr2>-%tky
          %msg = new_message_with_text(
            severity = if_abap_behv_message=>severity-success
            text     = |GSTR-2 pushed successfully for { <fs_get_gstr2>-accountingdocument }|
          )
        ) TO reported-zlep_gstr2_h.
      ELSE.
        APPEND VALUE #(
          %tky = <fs_get_gstr2>-%tky
          %msg = new_message_with_text(
            severity = if_abap_behv_message=>severity-error
            text     = |GSTR-2 push failed for { <fs_get_gstr2>-accountingdocument }: { lv_error }|
          )
        ) TO reported-zlep_gstr2_h.
      ENDIF.

    ENDLOOP.

  ENDMETHOD.

ENDCLASS.

