CLASS zlep_post_gstr2 DEFINITION
  PUBLIC
  FINAL
  CREATE PUBLIC .

  PUBLIC SECTION.
    METHODS get_gstr2
      IMPORTING
        iv_url                  TYPE string
        iv_inum                 TYPE string
        iv_ctin                 TYPE string
        iv_section              TYPE string
        iv_gstin                TYPE string
        iv_type                 TYPE string
        iv_idt                  TYPE string
        iv_ret_period           TYPE string
        iv_invoice_subtype_code TYPE string
*        lv_id_pass              TYPE string
*        lv_baseurl              TYPE string
*        lv_system               TYPE string
      RETURNING
        VALUE(lv_resp)          TYPE string.
  PROTECTED SECTION.
  PRIVATE SECTION.
ENDCLASS.



CLASS ZLEP_POST_GSTR2 IMPLEMENTATION.


  METHOD get_gstr2.

    DATA : lv_baseurl     TYPE string,
           lv_gstin       TYPE string,
           lv_auth_string TYPE string,
           lv_base64      TYPE string,
           lo_http_client TYPE REF TO if_web_http_client,
           lo_response    TYPE REF TO if_web_http_response,
           lv_url         TYPE string.

    READ ENTITIES OF zlep_i_gstin
    ENTITY zlep_i_gstin
    ALL FIELDS WITH VALUE #(
                             ( gstcode = iv_gstin )
                           )
    RESULT DATA(lt_gstin).

    READ TABLE lt_gstin ASSIGNING FIELD-SYMBOL(<fs_gstin>) INDEX 1.

    lv_baseurl = <fs_gstin>-baseurl.

    REPLACE ALL OCCURRENCES OF '''' IN lv_baseurl WITH ''.
    CONDENSE lv_baseurl NO-GAPS.

    CONDENSE <fs_gstin>-id NO-GAPS.
    CONDENSE <fs_gstin>-gstr2_password NO-GAPS.
    CONCATENATE <fs_gstin>-id ':' <fs_gstin>-gstr2_password INTO DATA(id_pass).
    CONDENSE id_pass NO-GAPS.

    "--------------------------------------------------------------
    " Determine SAP system
    "--------------------------------------------------------------
    DATA : lv_system TYPE c LENGTH 10.

    DATA(lv_system_id) = cl_abap_context_info=>get_system_url( ).

    FIND REGEX 'my([0-9]+)\.' IN lv_system_id SUBMATCHES DATA(lv_sys_id).

    CASE lv_sys_id.
      WHEN '438594'.
        lv_system = 'PRD'.
        lv_gstin  = iv_gstin.
        lv_url    = '/GO4GST/rest/API_GSTR2/GET_GSTR2/HONEYCOMB'.
      WHEN OTHERS.
        lv_system = 'TEST'.
        lv_gstin  = <fs_gstin>-gstin.
        lv_url    = '/GO4GST/rest/API_GSTR2/GET_GSTR2/VELOCEL'.
    ENDCASE.

    TRY.
        "--------------------------------------------------------------
        " Get GO4GST credentials
        "--------------------------------------------------------------
        lv_auth_string = id_pass.

        lv_base64 = cl_web_http_utility=>encode_base64(
                                                        unencoded = lv_auth_string
                                                      ).

        lo_http_client =
         cl_web_http_client_manager=>create_by_http_destination(
                                                                 cl_http_destination_provider=>create_by_url(
                                                                                                              lv_baseurl
                                                                                                            )
                                                               ).
        "----------------------------------------------------
        " Set API URL
        "----------------------------------------------------

        CASE iv_url.
          WHEN '1' OR '2'.
            DATA(url) = lv_url "'/GO4GST/rest/API_GSTR2/GET_GSTR2/VELOCEL'
                     && '?Inum='
                     && iv_inum
                     && '&Ctin='
                     && iv_ctin
                     && '&Section='
                     && iv_section
                     && '&Gstin='
                     && lv_gstin
                     && '&Type='
                     && iv_type
                     && '&Idt='
                     && iv_idt
                     && '&ret_period='
                     && iv_ret_period
                     && '&Invoice_subtype_code='
                     && iv_invoice_subtype_code.

            CASE lv_system.
              WHEN 'TEST'.
                lo_http_client->get_http_request( )->set_uri_path( url ).
              WHEN OTHERS.
                lo_http_client->get_http_request( )->set_uri_path( url ).
            ENDCASE.
        ENDCASE.

        "==================================================
        " Set Headers
        "==================================================

        lo_http_client->get_http_request( )->set_header_field(
                                                               i_name  = 'Content-Type'
                                                               i_value = 'application/json'
                                                             ).


        lo_http_client->get_http_request( )->set_header_field(
                                                               i_name  = 'Authorization'
                                                               i_value = |Basic { lv_base64 }|
                                                             ).

        "==================================================
        " Execute GET
        "==================================================

        lo_response = lo_http_client->execute(
                                               if_web_http_client=>get
                                             ).

        "--------------------------------------------------------
        " Return complete response JSON
        "--------------------------------------------------------

        lv_resp = lo_response->get_text( ).

        lo_http_client->close( ).

      CATCH cx_root INTO DATA(lx).
        lv_resp = lx->get_text( ).
    ENDTRY.

  ENDMETHOD.
ENDCLASS.
