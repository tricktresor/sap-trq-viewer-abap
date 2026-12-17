CLASS ltcl_parser DEFINITION FINAL FOR TESTING
  DURATION SHORT
  RISK LEVEL HARMLESS.

  PRIVATE SECTION.
    CLASS-DATA gs_request TYPE zif_trqv_types=>ty_request.

    CLASS-METHODS class_setup RAISING zcx_trqv_error.

    METHODS statistics FOR TESTING.
    METHODS comments FOR TESTING.
    METHODS header FOR TESTING.
    METHODS objects_linked_with_e071 FOR TESTING.
    METHODS tadir FOR TESTING.
    METHODS row_types FOR TESTING.
    METHODS fragment_and_strings FOR TESTING.
    METHODS delete_section_pattern FOR TESTING.
    METHODS raw_lines FOR TESTING.
    METHODS packed FOR TESTING.
    METHODS int2 FOR TESTING.
    METHODS int4_negative FOR TESTING RAISING zcx_trqv_error.
    METHODS float FOR TESTING.
    METHODS truncated_stream FOR TESTING.
    METHODS unknown_record FOR TESTING RAISING zcx_trqv_error.

    METHODS section
      IMPORTING
        !iv_tabname       TYPE string
        !iv_mode          TYPE string
      RETURNING
        VALUE(rs_section) TYPE zif_trqv_types=>ty_section.
    METHODS value
      IMPORTING
        !is_row         TYPE zif_trqv_types=>ty_row
        !iv_name        TYPE string
      RETURNING
        VALUE(rv_value) TYPE string.
    CLASS-METHODS record
      IMPORTING
        !iv_id           TYPE string
        !iv_payload      TYPE xstring OPTIONAL
      RETURNING
        VALUE(rv_record) TYPE xstring.
ENDCLASS.


CLASS ltcl_parser IMPLEMENTATION.

  METHOD class_setup.
    gs_request = zcl_trqv_parser=>parse_file(
      iv_data = zcl_trqv_test_data=>get( `FILE` )
      iv_mode = zcl_trqv_lzh_decompressor=>c_mode-own_only ).
  ENDMETHOD.

  METHOD section.
    LOOP AT gs_request-objects INTO DATA(ls_object).
      LOOP AT ls_object-sections INTO rs_section WHERE tabname = iv_tabname AND mode = iv_mode.
        RETURN.
      ENDLOOP.
    ENDLOOP.
    CLEAR rs_section.
  ENDMETHOD.

  METHOD value.
    rv_value = zcl_trqv_parser=>get_value( it_values = is_row-values iv_name = iv_name ).
  ENDMETHOD.

  METHOD record.
    DATA lv_len TYPE x LENGTH 4.
    DATA lv_id TYPE xstring.

    lv_id = cl_abap_codepage=>convert_to( source = iv_id codepage = `ISO-8859-1` ).
    lv_len = xstrlen( iv_payload ) + 6.
    CONCATENATE lv_len lv_id iv_payload INTO rv_record IN BYTE MODE.
  ENDMETHOD.

  METHOD statistics.
    cl_abap_unit_assert=>assert_equals( act = gs_request-statistics-blocks exp = zcl_trqv_test_data=>c_blocks ).
    cl_abap_unit_assert=>assert_equals( act = gs_request-statistics-bytes_unpacked exp = zcl_trqv_test_data=>c_stream_bytes ).
    cl_abap_unit_assert=>assert_equals( act = gs_request-statistics-records exp = zcl_trqv_test_data=>c_records ).
    cl_abap_unit_assert=>assert_equals( act = gs_request-statistics-catalogs exp = 7 ).
    cl_abap_unit_assert=>assert_equals( act = gs_request-statistics-unknown exp = 0 ).
    cl_abap_unit_assert=>assert_equals( act = gs_request-statistics-own_blocks exp = zcl_trqv_test_data=>c_blocks ).
    cl_abap_unit_assert=>assert_equals( act = gs_request-encoding exp = zif_trqv_types=>c_encoding-utf16le ).
  ENDMETHOD.

  METHOD comments.
    " dbtabpos line is ignored
    cl_abap_unit_assert=>assert_equals( act = lines( gs_request-comments ) exp = 3 ).
    cl_abap_unit_assert=>assert_equals( act = gs_request-comments[ 2 ] exp = `Source System = TST` ).
    cl_abap_unit_assert=>assert_equals( act = gs_request-header_lines[ 1 ] exp = `TST header line` ).
  ENDMETHOD.

  METHOD header.
    cl_abap_unit_assert=>assert_equals( act = gs_request-trkorr exp = `TSTK900001` ).
    cl_abap_unit_assert=>assert_equals( act = lines( gs_request-header_sections ) exp = 3 ).
    cl_abap_unit_assert=>assert_equals( act = lines( gs_request-header_sections[ 3 ]-rows ) exp = 3 ).
    cl_abap_unit_assert=>assert_equals(
      act = value( is_row = gs_request-header_sections[ 1 ]-rows[ 1 ] iv_name = `AS4USER` )
      exp = `DEVELOPER` ).
  ENDMETHOD.

  METHOD objects_linked_with_e071.
    DATA ls_object TYPE zif_trqv_types=>ty_object.

    " 1 object with data + 2 E071 entries without data = number of E071 rows
    cl_abap_unit_assert=>assert_equals( act = lines( gs_request-objects ) exp = 3 ).

    ls_object = gs_request-objects[ 1 ].
    cl_abap_unit_assert=>assert_equals( act = ls_object-pos exp = 1 ).
    cl_abap_unit_assert=>assert_equals( act = ls_object-object exp = `CLAS` ).
    cl_abap_unit_assert=>assert_equals( act = ls_object-obj_name exp = `ZCL_DEMO` ).
    cl_abap_unit_assert=>assert_equals( act = ls_object-has_data exp = abap_true ).
    cl_abap_unit_assert=>assert_not_initial( ls_object-e071 ).

    ls_object = gs_request-objects[ 2 ].
    cl_abap_unit_assert=>assert_equals( act = ls_object-pos exp = 2 ).
    cl_abap_unit_assert=>assert_equals( act = ls_object-object exp = `TABU` ).
    cl_abap_unit_assert=>assert_equals( act = ls_object-objfunc exp = `K` ).
    cl_abap_unit_assert=>assert_equals( act = ls_object-has_data exp = abap_false ).

    ls_object = gs_request-objects[ 3 ].
    cl_abap_unit_assert=>assert_equals( act = ls_object-pgmid exp = `CORR` ).
    cl_abap_unit_assert=>assert_equals( act = ls_object-object exp = `RELE` ).
  ENDMETHOD.

  METHOD tadir.
    cl_abap_unit_assert=>assert_equals(
      act = zcl_trqv_parser=>get_value( it_values = gs_request-objects[ 1 ]-tadir iv_name = `DEVCLASS` )
      exp = `$TMP` ).
    cl_abap_unit_assert=>assert_equals(
      act = zcl_trqv_parser=>get_value( it_values = gs_request-objects[ 1 ]-tadir iv_name = `CREATED_ON` )
      exp = `20240101` ).
  ENDMETHOD.

  METHOD row_types.
    DATA ls_section TYPE zif_trqv_types=>ty_section.
    DATA ls_row TYPE zif_trqv_types=>ty_row.

    ls_section = section( iv_tabname = `ZTEST` iv_mode = `REPC` ).
    cl_abap_unit_assert=>assert_equals( act = lines( ls_section-rows ) exp = 2 ).
    cl_abap_unit_assert=>assert_equals( act = ls_section-selkey exp = `ZCL_DEMO*` ).
    ls_row = ls_section-rows[ 1 ].
    cl_abap_unit_assert=>assert_equals( act = value( is_row = ls_row iv_name = `NAME` ) exp = `B` ).
    cl_abap_unit_assert=>assert_equals( act = value( is_row = ls_row iv_name = `POSITION` ) exp = `2` ).
    cl_abap_unit_assert=>assert_equals( act = value( is_row = ls_row iv_name = `SMALL` ) exp = `-2` ).
    cl_abap_unit_assert=>assert_equals( act = value( is_row = ls_row iv_name = `TINY` ) exp = `200` ).
    cl_abap_unit_assert=>assert_equals( act = value( is_row = ls_row iv_name = `AMOUNT` ) exp = `12345` ).
    cl_abap_unit_assert=>assert_equals( act = value( is_row = ls_row iv_name = `RATE` ) exp = `1.5` ).
    cl_abap_unit_assert=>assert_equals( act = value( is_row = ls_row iv_name = `RAWF` ) exp = `CAFE` ).
    " alignment field is not part of the row
    READ TABLE ls_row-values WITH KEY name = `ALIGN` TRANSPORTING NO FIELDS.
    cl_abap_unit_assert=>assert_subrc( exp = 4 ).

    ls_row = ls_section-rows[ 2 ].
    cl_abap_unit_assert=>assert_equals( act = value( is_row = ls_row iv_name = `AMOUNT` ) exp = `-42` ).
    cl_abap_unit_assert=>assert_equals( act = value( is_row = ls_row iv_name = `RATE` ) exp = `-0.25` ).
  ENDMETHOD.

  METHOD fragment_and_strings.
    DATA ls_section TYPE zif_trqv_types=>ty_section.

    ls_section = section( iv_tabname = `ZTEST` iv_mode = `REPC` ).
    " first row was split into 'F ' + '  '; strings follow in catalog order
    cl_abap_unit_assert=>assert_equals( act = value( is_row = ls_section-rows[ 1 ] iv_name = `TEXT` ) exp = `Hello World` ).
    cl_abap_unit_assert=>assert_equals( act = value( is_row = ls_section-rows[ 1 ] iv_name = `DATA` ) exp = `(3 bytes)` ).
    cl_abap_unit_assert=>assert_equals( act = value( is_row = ls_section-rows[ 2 ] iv_name = `TEXT` ) exp = `x` ).
    cl_abap_unit_assert=>assert_equals( act = value( is_row = ls_section-rows[ 2 ] iv_name = `DATA` ) exp = `(0 bytes)` ).
  ENDMETHOD.

  METHOD delete_section_pattern.
    DATA ls_section TYPE zif_trqv_types=>ty_section.

    ls_section = section( iv_tabname = `ZTEST` iv_mode = `DELL` ).
    cl_abap_unit_assert=>assert_equals( act = ls_section-is_delete exp = abap_true ).
    cl_abap_unit_assert=>assert_initial( ls_section-rows ).
    cl_abap_unit_assert=>assert_equals( act = ls_section-patterns[ 1 ] exp = `ZCL_DEMO*` ).
  ENDMETHOD.

  METHOD raw_lines.
    DATA ls_section TYPE zif_trqv_types=>ty_section.

    ls_section = section( iv_tabname = `ABAPREADREPOS` iv_mode = `REP` ).
    cl_abap_unit_assert=>assert_equals( act = ls_section-selkey exp = `ZCL_DEMO======================CU` ).
    cl_abap_unit_assert=>assert_equals( act = lines( ls_section-raw_lines ) exp = 4 ).
    cl_abap_unit_assert=>assert_equals( act = ls_section-raw_lines[ 1 ] exp = `K DEV` ).
    cl_abap_unit_assert=>assert_equals( act = ls_section-raw_lines[ 3 ] exp = `  PUBLIC SECTION.` ).
  ENDMETHOD.

  METHOD packed.
    cl_abap_unit_assert=>assert_equals( act = zcl_trqv_parser=>decode_packed( CONV xstring( '00012C' ) ) exp = `12` ).
    cl_abap_unit_assert=>assert_equals( act = zcl_trqv_parser=>decode_packed( CONV xstring( '00012D' ) ) exp = `-12` ).
    cl_abap_unit_assert=>assert_equals( act = zcl_trqv_parser=>decode_packed( CONV xstring( '0C' ) ) exp = `0` ).
    " invalid BCD is shown as hex
    cl_abap_unit_assert=>assert_equals( act = zcl_trqv_parser=>decode_packed( CONV xstring( 'AB1C' ) ) exp = `AB1C` ).
  ENDMETHOD.

  METHOD int2.
    cl_abap_unit_assert=>assert_equals( act = zcl_trqv_parser=>decode_int2( CONV xstring( 'FFFF' ) ) exp = -1 ).
    cl_abap_unit_assert=>assert_equals( act = zcl_trqv_parser=>decode_int2( CONV xstring( '0102' ) ) exp = 258 ).
  ENDMETHOD.

  METHOD int4_negative.
    " x of length 4 assigned to i: big endian, signed
    DATA lo_parser TYPE REF TO zcl_trqv_parser.
    DATA ls_catalog TYPE zif_trqv_types=>ty_catalog.
    DATA lt_values TYPE zif_trqv_types=>ty_values.

    ls_catalog-tabname = `T`.
    ls_catalog-fields = VALUE #( ( name = `A` type = 'I' length = 4 offset = 0 )
                                 ( name = `B` type = 'I' length = 4 offset = 4 ) ).
    ls_catalog-row_len = 8.
    CREATE OBJECT lo_parser.
    lt_values = lo_parser->decode_row( is_catalog = ls_catalog iv_line = CONV xstring( 'FFFFFFFF00000010' ) ).
    cl_abap_unit_assert=>assert_equals( act = lt_values[ 1 ]-value exp = `-1` ).
    cl_abap_unit_assert=>assert_equals( act = lt_values[ 2 ]-value exp = `16` ).
  ENDMETHOD.

  METHOD float.
    DATA lv_float TYPE f.

    lv_float = zcl_trqv_parser=>decode_float( CONV xstring( '3FF8000000000000' ) ).
    cl_abap_unit_assert=>assert_equals( act = lv_float exp = '1.5' ).
  ENDMETHOD.

  METHOD truncated_stream.
    DATA lo_parser TYPE REF TO zcl_trqv_parser.

    CREATE OBJECT lo_parser.
    TRY.
        lo_parser->feed( record( iv_id = ` *` iv_payload = CONV xstring( '41' ) ) ).
        lo_parser->finish( ).
        cl_abap_unit_assert=>fail( `exception expected` ).
      CATCH zcx_trqv_error INTO DATA(lx_error).
        cl_abap_unit_assert=>assert_equals( act = lx_error->mv_reason exp = zcx_trqv_error=>c_reason-truncated ).
    ENDTRY.
  ENDMETHOD.

  METHOD unknown_record.
    DATA lo_parser TYPE REF TO zcl_trqv_parser.
    DATA lv_stream TYPE xstring.
    DATA lv_part1 TYPE xstring.
    DATA lv_part2 TYPE xstring.
    DATA ls_request TYPE zif_trqv_types=>ty_request.

    DATA(lv_rec1) = record( iv_id = ` Q` iv_payload = CONV xstring( '4142' ) ).
    DATA(lv_rec2) = record( iv_id = ` Q` ).
    DATA(lv_rec3) = record( iv_id = ` Z` ).
    CONCATENATE lv_rec1 lv_rec2 lv_rec3 INTO lv_stream IN BYTE MODE.
    " records spanning chunks
    lv_part1 = lv_stream(5).
    lv_part2 = lv_stream+5.
    CREATE OBJECT lo_parser.
    lo_parser->feed( lv_part1 ).
    lo_parser->feed( lv_part2 ).
    ls_request = lo_parser->finish( ).
    cl_abap_unit_assert=>assert_equals( act = ls_request-statistics-records exp = 3 ).
    cl_abap_unit_assert=>assert_equals( act = ls_request-statistics-unknown exp = 2 ).
    cl_abap_unit_assert=>assert_equals( act = ls_request-statistics-unknown_ids exp = `' Q'` ).
  ENDMETHOD.

ENDCLASS.
