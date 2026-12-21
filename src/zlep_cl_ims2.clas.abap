CLASS zlep_cl_ims2 DEFINITION
  PUBLIC
  FINAL
  CREATE PUBLIC .

  PUBLIC SECTION.
    INTERFACES:
      if_oo_adt_classrun,
      if_apj_rt_run,
      if_apj_dt_defaults.

    TYPES: BEGIN OF lty_gstr2,
             gstin   TYPE c LENGTH 18,
             section TYPE c LENGTH 5,
             inum    TYPE c LENGTH 20,
             ctin    TYPE c LENGTH 15,
           END OF lty_gstr2.

    TYPES : lt_gstr2 TYPE TABLE OF lty_gstr2 WITH EMPTY KEY.

    METHODS get_data
      RETURNING VALUE(rt_data) TYPE lt_gstr2.

    METHODS process_data
      IMPORTING it_data TYPE lt_gstr2.

    METHODS: send_data.

  PROTECTED SECTION.
  PRIVATE SECTION.
ENDCLASS.



CLASS ZLEP_CL_IMS2 IMPLEMENTATION.


  METHOD if_oo_adt_classrun~main.
    send_data( ).
  ENDMETHOD.


  METHOD get_data.
    SELECT receiver_gstin, inv_typ, supplier_invoice, supplier_gstr
    FROM zlep_gstr2_h
    WHERE ims_status IN ('P','E')
    INTO TABLE @rt_data.
  ENDMETHOD.


  METHOD process_data.

    TYPES : BEGIN OF lty_resp,
              val           TYPE c LENGTH 20,
              samt          TYPE c LENGTH 20,
              txval         TYPE c LENGTH 20,
              section       TYPE c LENGTH 5,
              camt          TYPE c LENGTH 20,
              gstin         TYPE c LENGTH 15,
              inum          TYPE c LENGTH 20,
              iamt          TYPE c LENGTH 20,
              stin          TYPE c LENGTH 15,
              inv_typ       TYPE c LENGTH 5,
              supfilingdt   TYPE c LENGTH 25,
              pos           TYPE c LENGTH 2,
              idt           TYPE c LENGTH 10,
              action        TYPE c LENGTH 1,
              supfilingpref TYPE c LENGTH 20,
            END OF lty_resp.

    TYPES :      ltt_resp TYPE STANDARD TABLE OF lty_resp WITH EMPTY KEY.

    TYPES:
      BEGIN OF lty_ims_resp,
        data TYPE ltt_resp,
      END OF lty_ims_resp.

    DATA :lv_json TYPE string,
          ls_resp TYPE lty_ims_resp,
          lt_ims2 TYPE TABLE FOR CREATE zlep_i_ims2.

    LOOP AT it_data ASSIGNING FIELD-SYMBOL(<fs_data>).

      CLEAR lv_json.
      lv_json =
          |\{| &&
          |"gstin":"{ <fs_data>-gstin }",| &&
          |"section":"{ <fs_data>-section }",| &&
          |"inum":"{ <fs_data>-inum }",| &&
          |"ctin":"{ <fs_data>-ctin }",| &&
          |\}|.

      TRY.
          DATA(lo_post) = NEW zlep_cl_post( ).
          DATA(lv_resp) = lo_post->post_json(
                                              lv_url   = '13'
                                              lv_json  = lv_json
                                              lv_gstin = <fs_data>-gstin
                                            ).
        CATCH cx_root INTO DATA(lx_error).
          lv_resp = lx_error->get_text( ).
      ENDTRY.

      IF lv_resp IS NOT INITIAL.
        CLEAR ls_resp.

        TRY.
            /ui2/cl_json=>deserialize(
                                       EXPORTING
                                         json = lv_resp
                                       CHANGING
                                         data = ls_resp
                                     ).
          CATCH cx_root INTO DATA(lx_root).
            RETURN.
        ENDTRY.

      ENDIF.

      LOOP AT ls_resp-data INTO DATA(ls_data).

        SELECT SINGLE inum, gstin, stin
        FROM zlep_i_ims2
        WHERE inum  = @ls_data-inum
          AND gstin = @ls_data-gstin
          AND stin  = @ls_data-stin
        INTO @DATA(ls_ims2).

        CASE ls_ims2.
          WHEN ''.
            CLEAR lt_ims2.
            APPEND VALUE #(
                            %cid          = |IMS_{ sy-tabix }|
                            inum          = ls_data-inum
                            gstin         = ls_data-gstin
                            stin          = ls_data-stin
                            val           = ls_data-val
                            samt          = ls_data-samt
                            txval         = ls_data-txval
                            isection      = ls_data-section
                            camt          = ls_data-camt
                            iamt          = ls_data-iamt
                            invtyp        = ls_data-inv_typ
                            supfilingdt   = ls_data-supfilingdt
                            pos           = ls_data-pos
                            idt           = ls_data-idt
                            action        = ls_data-action
                            supfilingpref = ls_data-supfilingpref
                          ) TO lt_ims2.
            MODIFY ENTITIES OF zlep_i_ims2
            ENTITY zlep_i_ims2
            CREATE FIELDS (
                            inum
                            gstin
                            stin
                            val
                            samt
                            txval
                            isection
                            camt
                            iamt
                            invtyp
                            supfilingdt
                            pos
                            idt
                            action
                            supfilingpref
                          )
            WITH lt_ims2
            MAPPED DATA(lt_mapped_create)
            FAILED DATA(lt_failed_create)
            REPORTED DATA(lt_reported_create).

            COMMIT ENTITIES
            RESPONSE OF zlep_i_ims2
            FAILED DATA(lt_failed_commit)
            REPORTED DATA(lt_reported_commit).

            CLEAR lt_ims2.

          WHEN OTHERS.
            MODIFY ENTITIES OF zlep_i_ims2
            ENTITY zlep_i_ims2
            UPDATE FIELDS (
                            val
                            samt
                            txval
                            isection
                            camt
                            iamt
                            invtyp
                            supfilingdt
                            pos
                            idt
                            action
                            supfilingpref
                          )
            WITH VALUE #(
                          (
                            %key-inum     = ls_data-inum
                            %key-gstin    = ls_data-gstin
                            %key-stin     = ls_data-stin
                            val           = ls_data-val
                            samt          = ls_data-samt
                            txval         = ls_data-txval
                            isection      = ls_data-section
                            camt          = ls_data-camt
                            iamt          = ls_data-iamt
                            invtyp        = ls_data-inv_typ
                            supfilingdt   = ls_data-supfilingdt
                            pos           = ls_data-pos
                            idt           = ls_data-idt
                            action        = ls_data-action
                            supfilingpref = ls_data-supfilingpref
                          )
                        ).
        ENDCASE.

      ENDLOOP.
    ENDLOOP.

  ENDMETHOD.


  METHOD send_data.
    DATA(rt_data) = get_data( ).
    IF rt_data IS NOT INITIAL.
      process_data( it_data = rt_data ).
    ELSE.
      RETURN.
    ENDIF.
  ENDMETHOD.


  METHOD if_apj_dt_defaults~fill_attribute_defaults.
  ENDMETHOD.


  METHOD if_apj_rt_run~execute.
  ENDMETHOD.
ENDCLASS.
