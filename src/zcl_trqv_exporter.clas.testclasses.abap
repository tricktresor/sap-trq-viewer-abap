CLASS ltcl_exporter DEFINITION FINAL FOR TESTING
  DURATION SHORT
  RISK LEVEL HARMLESS.

  PRIVATE SECTION.
    DATA mo_cut TYPE REF TO zcl_trqv_exporter.

    METHODS setup RAISING zcx_trqv_error.
    METHODS csv_object_list FOR TESTING.
    METHODS csv_quoting FOR TESTING.
    METHODS source_file_names FOR TESTING.
ENDCLASS.


CLASS ltcl_exporter IMPLEMENTATION.

  METHOD setup.
    DATA lo_describer TYPE REF TO zcl_trqv_describer.

    CREATE OBJECT lo_describer
      EXPORTING
        is_request  = zcl_trqv_parser=>parse_file( iv_data = zcl_trqv_test_data=>get( `FILE` )
                                                   iv_mode = zcl_trqv_lzh_decompressor=>c_mode-own_only )
        iv_language     = 'E'
        iv_system_texts = abap_false.
    CREATE OBJECT mo_cut EXPORTING io_describer = lo_describer.
  ENDMETHOD.

  METHOD csv_object_list.
    DATA lt_lines TYPE string_table.

    lt_lines = mo_cut->object_list_csv( ).
    cl_abap_unit_assert=>assert_equals( act = lines( lt_lines ) exp = 4 ).
    cl_abap_unit_assert=>assert_equals( act = lt_lines[ 2 ] exp = `1;R3TR;CLAS;ZCL_DEMO;Demo class;$TMP;DEVELOPER;TST;;X` ).
  ENDMETHOD.

  METHOD csv_quoting.
    cl_abap_unit_assert=>assert_equals( act = zcl_trqv_exporter=>csv_field( `a;"b"` ) exp = `"a;""b"""` ).
    cl_abap_unit_assert=>assert_equals( act = zcl_trqv_exporter=>csv_field( `plain` ) exp = `plain` ).
  ENDMETHOD.

  METHOD source_file_names.
    DATA lt_files TYPE zcl_trqv_exporter=>ty_files.

    lt_files = mo_cut->source_files( ).
    cl_abap_unit_assert=>assert_equals( act = lines( lt_files ) exp = 1 ).
    cl_abap_unit_assert=>assert_equals( act = lt_files[ 1 ]-filename exp = `zcl_demo.clas.abap` ).
  ENDMETHOD.

ENDCLASS.
