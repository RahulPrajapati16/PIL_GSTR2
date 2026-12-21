CLASS zlep_cl_gstr2b DEFINITION
  PUBLIC
  FINAL
  CREATE PUBLIC .

  PUBLIC SECTION.
    INTERFACES :
      if_oo_adt_classrun,
      if_apj_rt_run,
      if_apj_dt_defaults.

    TYPES ty_t_header TYPE STANDARD TABLE OF zlep_gstr2_h
          WITH EMPTY KEY.

    METHODS get_data
      RETURNING VALUE(rt_data) TYPE ty_t_header.

    METHODS send_data.

    METHODS get_gstr2_data
      IMPORTING iv_header     TYPE ty_t_header
      RETURNING VALUE(rv_msg) TYPE string.


  PROTECTED SECTION.
  PRIVATE SECTION.
ENDCLASS.



CLASS ZLEP_CL_GSTR2B IMPLEMENTATION.


  METHOD if_oo_adt_classrun~main.
    send_data( ).
  ENDMETHOD.


  METHOD if_apj_rt_run~execute.
  ENDMETHOD.


  METHOD if_apj_dt_defaults~fill_attribute_defaults.
  ENDMETHOD.


  METHOD get_data.
    SELECT *
    FROM zlep_gstr2_h
    WHERE gstrb_status = 'P'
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

    TYPES: BEGIN OF ty_itm_det,
             samt  TYPE string,
             csamt TYPE string,
             txval TYPE string,
             irt   TYPE string,
             camt  TYPE string,
             iamt  TYPE string,
           END OF ty_itm_det.


    TYPES: BEGIN OF ty_itms,
             num     TYPE string,
             itm_det TYPE ty_itm_det,
           END OF ty_itms.

    TYPES tt_itms TYPE STANDARD TABLE OF ty_itms WITH EMPTY KEY.


    TYPES: BEGIN OF ty_reconcilation,
             bucket             TYPE string,
             itc_claimed        TYPE string,
             probable_match     TYPE string,
             mismatch_parameter TYPE string,
             extra_inf1         TYPE string,
             extra_inf          TYPE string,
             extra_inf3         TYPE string,
             tax_mismatch       TYPE string,
             extra_inf2         TYPE string,
             itc_month_3b       TYPE string,
             remarks            TYPE string,
             actions            TYPE string,
             recon_date         TYPE string,
             recon_range        TYPE string,
           END OF ty_reconcilation.


    TYPES: BEGIN OF ty_document_total,
             val   TYPE string,
             samt  TYPE string,
             csamt TYPE string,
             txval TYPE string,
             camt  TYPE string,
             iamt  TYPE string,
           END OF ty_document_total.


    TYPES: BEGIN OF ty_inv,
             itcavl            TYPE string,
             dtcancel          TYPE string,
             nt_num            TYPE string,
             section           TYPE string,
             fp                TYPE string,
             rsn               TYPE string,
             inum              TYPE string,
             source            TYPE string,
             srctyp            TYPE string,
             pos               TYPE string,
             val               TYPE string,
             itms              TYPE tt_itms,
             irn               TYPE string,
             reconcilation     TYPE ty_reconcilation,
             atyp              TYPE string,
             irngendate        TYPE string,
             gstr2a_fetch_date TYPE string,
             cfs               TYPE string,
             alternate_fp      TYPE string,
             inv_typ           TYPE string,
             document_total    TYPE ty_document_total,
             idt               TYPE string,
             rchrg             TYPE string,
             fldtr1            TYPE string,
             is_3bcreated      TYPE string,
             flprdr1           TYPE string,
           END OF ty_inv.

    TYPES tt_inv TYPE STANDARD TABLE OF ty_inv WITH EMPTY KEY.


    TYPES: BEGIN OF ty_data,
             inv       TYPE tt_inv,
             ctin_name TYPE string,
             ctin      TYPE string,
             gstin     TYPE string,
             sections  TYPE string,
           END OF ty_data.


    TYPES: BEGIN OF ty_response,
             status       TYPE string,
             data         TYPE ty_data,
             errordetails TYPE string,
             infodtls     TYPE string,
           END OF ty_response.

    DATA:
          ls_json TYPE ty_response.

    DATA: lv_today       TYPE c LENGTH 10,
          lv_baseurl     TYPE string,
          lv_gstin       TYPE c LENGTH 15,
          lt_create_head TYPE TABLE FOR CREATE zlep_i_gstr2b_h,
          lt_create_item TYPE TABLE FOR CREATE zlep_i_gstr2b_i,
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
                                         iv_type                 = 'Recon2B'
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

          SELECT SINGLE invoice_no
          FROM zlep_i_gstr2b_h
          WHERE invoice_no = @<fs_header>-inum
          INTO @DATA(ls_inv).

          CASE ls_inv.

            WHEN ''.
              CLEAR lt_create_head.

              "======================================================
              " Create Header Record
              "======================================================
              APPEND VALUE #(
                              %cid               = |HDR_{ <fs_header>-inum }|
                              invoice_no         = <fs_header>-inum
                              itcavl             = <fs_header>-itcavl
                              cancel_date        = <fs_header>-dtcancel
                              ntnum              = <fs_header>-nt_num
                              fp                 = <fs_header>-fp
                              reason             = <fs_header>-rsn
                              source             = <fs_header>-source
                              srctyp             = <fs_header>-srctyp
                              pos                = <fs_header>-pos
                              inv_val            = <fs_header>-val
                              irn                = <fs_header>-irn
                              reconbucket        = <fs_header>-reconcilation-bucket
                              itc_claimed        = <fs_header>-reconcilation-itc_claimed
                              probable_match     = <fs_header>-reconcilation-probable_match
                              mismatch_parameter = <fs_header>-reconcilation-mismatch_parameter
                              extra_inf1         = <fs_header>-reconcilation-extra_inf1
                              extra_inf          = <fs_header>-reconcilation-extra_inf
                              extra_inf3         = <fs_header>-reconcilation-extra_inf3
                              tax_mismatch       = <fs_header>-reconcilation-tax_mismatch
                              extra_inf2         = <fs_header>-reconcilation-extra_inf2
                              itc_month_3b       = <fs_header>-reconcilation-itc_month_3b
                              remarks            = <fs_header>-reconcilation-remarks
                              actions            = <fs_header>-reconcilation-actions
                              recon_date         = <fs_header>-reconcilation-recon_date
                              recon_range        = <fs_header>-reconcilation-recon_range
                              atyp               = <fs_header>-atyp
                              irn_gen_date       = <fs_header>-irngendate
                              gstr2a_fetch_date  = <fs_header>-gstr2a_fetch_date
                              cfs                = <fs_header>-cfs
                              alternate_fp       = <fs_header>-alternate_fp
                              inv_typ            = <fs_header>-inv_typ
                              document_totalval  = <fs_header>-document_total-val
                              samt               = <fs_header>-document_total-samt
                              csamt              = <fs_header>-document_total-csamt
                              taxable_val        = <fs_header>-document_total-txval
                              camt               = <fs_header>-document_total-camt
                              iamt               = <fs_header>-document_total-iamt
                              inv_dt             = <fs_header>-idt
                              reverse_chrg       = <fs_header>-rchrg
                              fldtr1             = <fs_header>-fldtr1
                              is_3bcreated       = <fs_header>-is_3bcreated
                              flprdr1            = <fs_header>-flprdr1
                              supplier_name      = ls_json-data-ctin_name
                              suppgstin          = ls_json-data-ctin
                              plantgstin         = ls_json-data-gstin
                              sections           = ls_json-data-sections
                              errordetails       = ls_json-errordetails
                              infodtls           = ls_json-infodtls
                            ) TO lt_create_head.

              MODIFY ENTITIES OF zlep_i_gstr2b_h
              ENTITY zlep_i_gstr2b_h
              CREATE FIELDS (
                              invoice_no
                              itcavl
                              cancel_date
                              ntnum
                              fp
                              reason
                              source
                              srctyp
                              pos
                              inv_val
                              irn
                              reconbucket
                              itc_claimed
                              probable_match
                              mismatch_parameter
                              extra_inf1
                              extra_inf
                              extra_inf3
                              tax_mismatch
                              extra_inf2
                              itc_month_3b
                              remarks
                              actions
                              recon_date
                              recon_range
                              atyp
                              irn_gen_date
                              gstr2a_fetch_date
                              cfs
                              alternate_fp
                              inv_typ
                              document_totalval
                              samt
                              csamt
                              taxable_val
                              camt
                              iamt
                              inv_dt
                              reverse_chrg
                              fldtr1
                              is_3bcreated
                              flprdr1
                              supplier_name
                              suppgstin
                              plantgstin
                              sections
                              errordetails
                              infodtls
                            ) WITH lt_create_head.

*              COMMIT ENTITIES
*              RESPONSE OF zlep_i_gstr2b_h
*              FAILED DATA(lt_failed_hn)
*              REPORTED DATA(lt_reported_hn).

              "======================================================
              " Create Item Record
              "======================================================
              LOOP AT <fs_header>-itms ASSIGNING FIELD-SYMBOL(<fs_item>).

                CLEAR lt_create_item.

                APPEND VALUE #(
                                %cid    = |ITM_{ <fs_item>-num }|
                                inum    = <fs_header>-inum
                                itemnum = <fs_item>-num
                                samt    = <fs_item>-itm_det-samt
                                csamt   = <fs_item>-itm_det-csamt
                                txval   = <fs_item>-itm_det-txval
                                irt     = <fs_item>-itm_det-irt
                                camt    = <fs_item>-itm_det-camt
                                iamt    = <fs_item>-itm_det-iamt
                              ) TO lt_create_item.

                MODIFY ENTITIES OF zlep_i_gstr2b_i
                ENTITY zlep_i_gstr2b_i
                CREATE FIELDS (
                                inum
                                itemnum
                                samt
                                csamt
                                txval
                                irt
                                camt
                                iamt
                              ) WITH lt_create_item.

*                COMMIT ENTITIES
*                RESPONSE OF zlep_i_gstr2b_i
*                FAILED DATA(lt_failed_in)
*                REPORTED DATA(lt_reported_in).

              ENDLOOP.

            WHEN OTHERS.

              "======================================================
              " Modify Header Record
              "======================================================
              MODIFY ENTITIES OF zlep_i_gstr2b_h
              ENTITY zlep_i_gstr2b_h
              UPDATE FIELDS (
*                              invoice_no
                              itcavl
                              cancel_date
                              ntnum
                              fp
                              reason
                              source
                              srctyp
                              pos
                              inv_val
                              irn
                              reconbucket
                              itc_claimed
                              probable_match
                              mismatch_parameter
                              extra_inf1
                              extra_inf
                              extra_inf3
                              tax_mismatch
                              extra_inf2
                              itc_month_3b
                              remarks
                              actions
                              recon_date
                              recon_range
                              atyp
                              irn_gen_date
                              gstr2a_fetch_date
                              cfs
                              alternate_fp
                              inv_typ
                              document_totalval
                              samt
                              csamt
                              taxable_val
                              camt
                              iamt
                              inv_dt
                              reverse_chrg
                              fldtr1
                              is_3bcreated
                              flprdr1
                              supplier_name
                              suppgstin
                              plantgstin
                              sections
                              errordetails
                              infodtls
                            )
              WITH VALUE #(
                            (
                              %key-invoice_no    = <fs_header>-inum
                              %key-plantgstin    = ls_json-data-gstin
                              %key-suppgstin     = ls_json-data-ctin
                              itcavl             = <fs_header>-itcavl
                              cancel_date        = <fs_header>-dtcancel
                              ntnum              = <fs_header>-nt_num
                              fp                 = <fs_header>-fp
                              reason             = <fs_header>-rsn
                              source             = <fs_header>-source
                              srctyp             = <fs_header>-srctyp
                              pos                = <fs_header>-pos
                              inv_val            = <fs_header>-val
                              irn                = <fs_header>-irn
                              reconbucket        = <fs_header>-reconcilation-bucket
                              itc_claimed        = <fs_header>-reconcilation-itc_claimed
                              probable_match     = <fs_header>-reconcilation-probable_match
                              mismatch_parameter = <fs_header>-reconcilation-mismatch_parameter
                              extra_inf1         = <fs_header>-reconcilation-extra_inf1
                              extra_inf          = <fs_header>-reconcilation-extra_inf
                              extra_inf3         = <fs_header>-reconcilation-extra_inf3
                              tax_mismatch       = <fs_header>-reconcilation-tax_mismatch
                              extra_inf2         = <fs_header>-reconcilation-extra_inf2
                              itc_month_3b       = <fs_header>-reconcilation-itc_month_3b
                              remarks            = <fs_header>-reconcilation-remarks
                              actions            = <fs_header>-reconcilation-actions
                              recon_date         = <fs_header>-reconcilation-recon_date
                              recon_range        = <fs_header>-reconcilation-recon_range
                              atyp               = <fs_header>-atyp
                              irn_gen_date       = <fs_header>-irngendate
                              gstr2a_fetch_date  = <fs_header>-gstr2a_fetch_date
                              cfs                = <fs_header>-cfs
                              alternate_fp       = <fs_header>-alternate_fp
                              inv_typ            = <fs_header>-inv_typ
                              document_totalval  = <fs_header>-document_total-val
                              samt               = <fs_header>-document_total-samt
                              csamt              = <fs_header>-document_total-csamt
                              taxable_val        = <fs_header>-document_total-txval
                              camt               = <fs_header>-document_total-camt
                              iamt               = <fs_header>-document_total-iamt
                              inv_dt             = <fs_header>-idt
                              reverse_chrg       = <fs_header>-rchrg
                              fldtr1             = <fs_header>-fldtr1
                              is_3bcreated       = <fs_header>-is_3bcreated
                              flprdr1            = <fs_header>-flprdr1
                              supplier_name      = ls_json-data-ctin_name
                              sections           = ls_json-data-sections
                              errordetails       = ls_json-errordetails
                              infodtls           = ls_json-infodtls
                            )
                          ).

              "======================================================
              " Modify Item Record
              "======================================================
              LOOP AT <fs_header>-itms ASSIGNING FIELD-SYMBOL(<fs_item1>).

                CLEAR lt_create_item.

                MODIFY ENTITIES OF zlep_i_gstr2b_i
                ENTITY zlep_i_gstr2b_i
                UPDATE FIELDS (
                                samt
                                csamt
                                txval
                                irt
                                camt
                                iamt
                              )
                WITH VALUE #(
                              (
                                %key-inum    = <fs_header>-inum
                                %key-itemnum = <fs_item1>-num
                                samt         = <fs_item>-itm_det-samt
                                csamt        = <fs_item>-itm_det-csamt
                                txval        = <fs_item>-itm_det-txval
                                irt          = <fs_item>-itm_det-irt
                                camt         = <fs_item>-itm_det-camt
                                iamt         = <fs_item>-itm_det-iamt
                              )
                            ).
              ENDLOOP.

          ENDCASE.

        ENDLOOP.

      ENDIF.

    ENDLOOP.

  ENDMETHOD.
ENDCLASS.
