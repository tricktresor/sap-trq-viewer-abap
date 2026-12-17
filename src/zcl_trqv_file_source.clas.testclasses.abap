CLASS ltcl_file_source DEFINITION FINAL FOR TESTING
  DURATION SHORT
  RISK LEVEL HARMLESS.

  PRIVATE SECTION.
    METHODS names_for_request FOR TESTING RAISING zcx_trqv_error.
    METHODS invalid_request FOR TESTING.
    METHODS request_from_file FOR TESTING.
    METHODS partner_of_data_file FOR TESTING.
    METHODS partner_keeps_case FOR TESTING.
    METHODS partner_windows FOR TESTING.
    METHODS split_path FOR TESTING.
    METHODS traversal_rejected FOR TESTING.
ENDCLASS.


CLASS ltcl_file_source IMPLEMENTATION.

  METHOD names_for_request.
    DATA lv_data TYPE string.
    DATA lv_cofile TYPE string.

    zcl_trqv_file_source=>file_names_for_request( EXPORTING iv_trkorr      = `devk900123`
                                                  IMPORTING ev_data_name   = lv_data
                                                            ev_cofile_name = lv_cofile ).
    cl_abap_unit_assert=>assert_equals( act = lv_data exp = `R900123.DEV` ).
    cl_abap_unit_assert=>assert_equals( act = lv_cofile exp = `K900123.DEV` ).
  ENDMETHOD.

  METHOD invalid_request.
    TRY.
        zcl_trqv_file_source=>file_names_for_request( iv_trkorr = `DEV900123` ).
        cl_abap_unit_assert=>fail( `exception expected` ).
      CATCH zcx_trqv_error ##NO_HANDLER.
    ENDTRY.
  ENDMETHOD.

  METHOD request_from_file.
    cl_abap_unit_assert=>assert_equals(
      act = zcl_trqv_file_source=>request_from_file_name( `/usr/sap/trans/data/R900123.DEV` )
      exp = `DEVK900123` ).
  ENDMETHOD.

  METHOD partner_of_data_file.
    DATA lt_paths TYPE string_table.

    lt_paths = zcl_trqv_file_source=>partner_candidates( `/usr/sap/trans/data/R900123.DEV` ).
    cl_abap_unit_assert=>assert_equals( act = lines( lt_paths ) exp = 2 ).
    cl_abap_unit_assert=>assert_equals( act = lt_paths[ 1 ] exp = `/usr/sap/trans/data/K900123.DEV` ).
    cl_abap_unit_assert=>assert_equals( act = lt_paths[ 2 ] exp = `/usr/sap/trans/cofiles/K900123.DEV` ).
  ENDMETHOD.

  METHOD partner_keeps_case.
    DATA lt_paths TYPE string_table.

    lt_paths = zcl_trqv_file_source=>partner_candidates( `/tmp/cofiles/k900123.dev` ).
    cl_abap_unit_assert=>assert_equals( act = lt_paths[ 1 ] exp = `/tmp/cofiles/r900123.dev` ).
    cl_abap_unit_assert=>assert_equals( act = lt_paths[ 2 ] exp = `/tmp/data/r900123.dev` ).
  ENDMETHOD.

  METHOD partner_windows.
    DATA lt_paths TYPE string_table.

    lt_paths = zcl_trqv_file_source=>partner_candidates( `C:\trans\cofiles\K900123.DEV` ).
    cl_abap_unit_assert=>assert_equals( act = lt_paths[ 1 ] exp = `C:\trans\cofiles\R900123.DEV` ).
    cl_abap_unit_assert=>assert_equals( act = lt_paths[ 2 ] exp = `C:\trans\data\R900123.DEV` ).
  ENDMETHOD.

  METHOD split_path.
    DATA lv_dir TYPE string.
    DATA lv_file TYPE string.

    zcl_trqv_file_source=>split_path( EXPORTING iv_path      = `/a/b/R1.DEV`
                                      IMPORTING ev_directory = lv_dir
                                                ev_file      = lv_file ).
    cl_abap_unit_assert=>assert_equals( act = lv_dir exp = `/a/b` ).
    cl_abap_unit_assert=>assert_equals( act = lv_file exp = `R1.DEV` ).
  ENDMETHOD.

  METHOD traversal_rejected.
    DATA lo_cut TYPE REF TO zcl_trqv_file_source.

    CREATE OBJECT lo_cut EXPORTING iv_location = zcl_trqv_file_source=>c_location-server.
    TRY.
        lo_cut->read( `/usr/sap/trans/data/../../../etc/passwd` ).
        cl_abap_unit_assert=>fail( `exception expected` ).
      CATCH zcx_trqv_error INTO DATA(lx_error).
        cl_abap_unit_assert=>assert_equals( act = lx_error->mv_reason exp = zcx_trqv_error=>c_reason-invalid_path ).
    ENDTRY.
  ENDMETHOD.

ENDCLASS.
