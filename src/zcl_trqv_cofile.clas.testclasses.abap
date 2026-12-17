CLASS ltcl_cofile DEFINITION FINAL FOR TESTING
  DURATION SHORT
  RISK LEVEL HARMLESS.

  PRIVATE SECTION.
    METHODS parse_file FOR TESTING.
    METHODS unknown_step FOR TESTING.
    METHODS no_step_line FOR TESTING.
    METHODS empty FOR TESTING.
ENDCLASS.


CLASS ltcl_cofile IMPLEMENTATION.

  METHOD parse_file.
    DATA ls_cofile TYPE zif_trqv_types=>ty_cofile.

    ls_cofile = zcl_trqv_cofile=>parse( zcl_trqv_test_data=>get( `COFILE` ) ).
    cl_abap_unit_assert=>assert_equals( act = ls_cofile-found exp = abap_true ).
    cl_abap_unit_assert=>assert_equals( act = ls_cofile-header exp = `TST K` ).
    cl_abap_unit_assert=>assert_equals( act = lines( ls_cofile-steps ) exp = 3 ).
    cl_abap_unit_assert=>assert_equals( act = ls_cofile-steps[ 1 ]-step_text exp = `Export` ).
    cl_abap_unit_assert=>assert_equals( act = ls_cofile-steps[ 2 ]-sid exp = `QAS` ).
    cl_abap_unit_assert=>assert_equals( act = ls_cofile-steps[ 2 ]-rc exp = `0004` ).
    cl_abap_unit_assert=>assert_equals( act = ls_cofile-steps[ 2 ]-timestamp exp = `20240102120000` ).
    cl_abap_unit_assert=>assert_equals( act = ls_cofile-steps[ 2 ]-rest exp = `tmsadm qashost` ).
  ENDMETHOD.

  METHOD unknown_step.
    cl_abap_unit_assert=>assert_equals( act = zcl_trqv_cofile=>step_text( `f` ) exp = `?` ).
    cl_abap_unit_assert=>assert_equals( act = zcl_trqv_cofile=>step_text( `<` ) exp = `?` ).
    cl_abap_unit_assert=>assert_equals( act = zcl_trqv_cofile=>step_text( `I` ) exp = `Main import` ).
  ENDMETHOD.

  METHOD no_step_line.
    DATA ls_cofile TYPE zif_trqv_types=>ty_cofile.

    ls_cofile = zcl_trqv_cofile=>parse_lines( VALUE #( ( `HEAD` ) ( `QAS I 04 20240102120000 x` ) ( `QA I 0004 20240102120000 x` ) ) ).
    cl_abap_unit_assert=>assert_equals( act = ls_cofile-header exp = `HEAD` ).
    cl_abap_unit_assert=>assert_initial( ls_cofile-steps ).
  ENDMETHOD.

  METHOD empty.
    cl_abap_unit_assert=>assert_equals( act = zcl_trqv_cofile=>parse( VALUE #( ) )-found exp = abap_false ).
  ENDMETHOD.

ENDCLASS.
