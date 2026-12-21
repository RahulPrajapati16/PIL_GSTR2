CLASS zlep_cl_ims1 DEFINITION
  PUBLIC
  FINAL
  CREATE PUBLIC.

  PUBLIC SECTION.
    INTERFACES:
      if_oo_adt_classrun,
      if_apj_rt_run,
      if_apj_dt_defaults.
    METHODS:
      send_daily_ims.

    TYPES:
      BEGIN OF lty_gstr,
        gstr TYPE c LENGTH 18,
      END OF lty_gstr.

    TYPES:
      BEGIN OF lty_section,
        section TYPE c LENGTH 5,
      END OF lty_section.

    TYPES:
      lt_gstr    TYPE STANDARD TABLE OF lty_gstr WITH EMPTY KEY,
      lt_section TYPE STANDARD TABLE OF lty_section WITH EMPTY KEY.

    METHODS get_gst_data
      RETURNING VALUE(rt_data) TYPE lt_gstr.

    METHODS get_section_data
      RETURNING VALUE(rt_section) TYPE lt_section.

    METHODS process_ims
      IMPORTING it_gst     TYPE lt_gstr
                it_section TYPE lt_section.

  PRIVATE SECTION.
ENDCLASS.



CLASS ZLEP_CL_IMS1 IMPLEMENTATION.


  METHOD if_oo_adt_classrun~main.
    send_daily_ims( ).
  ENDMETHOD.


  METHOD send_daily_ims.
    DATA(lt_gst) = get_gst_data( ).
    DATA(lt_section) = get_section_data( ).

    IF lt_gst IS INITIAL." OR lt_section IS INITIAL.
      RETURN.
    ENDIF.
    process_ims( it_gst = lt_gst it_section = lt_section ).
  ENDMETHOD.


  METHOD get_gst_data.
    SELECT DISTINCT in_gstidentificationnumber
    FROM i_in_businessplacetaxdetail
    INTO TABLE @rt_data.
  ENDMETHOD.


  METHOD get_section_data.
    SELECT DISTINCT value_low
     FROM zlep_i_ims1_sec
    INTO TABLE @DATA(rt_sec).
  ENDMETHOD.


  METHOD process_ims.

    DATA:
      lv_json     TYPE string,
      lv_response TYPE string.

    LOOP AT it_gst INTO DATA(ls_gst).

      LOOP AT it_section INTO DATA(ls_section).

        lv_json =
          |\{| &&
          |"gstin":"{ ls_gst-gstr }",| &&
          |"section":"{ ls_section-section }",| &&
          |"dbtype":"Y"| &&
          |\}|.

        TRY.
            DATA(lo_post) = NEW zlep_cl_post( ).
            lv_response = lo_post->post_json(
                                              lv_url  = '12'
                                              lv_json = lv_json
                                              lv_gstin = ls_gst-gstr
                                            ).
          CATCH cx_root INTO DATA(lx_error).
            lv_response = lx_error->get_text( ).
        ENDTRY.

      ENDLOOP.

    ENDLOOP.

  ENDMETHOD.


  METHOD if_apj_dt_defaults~fill_attribute_defaults.
  ENDMETHOD.


  METHOD if_apj_rt_run~execute.
    send_daily_ims( ).
  ENDMETHOD.
ENDCLASS.
