"! <p class="shorttext synchronized">TRQ viewer: record stream parser</p>
"! Evaluates the decompressed record stream of a transport data file:
"! table catalogs, sections, rows, strings, objects, link to E071.
"! The stream is fed in chunks (one per block), records may span chunks.
CLASS zcl_trqv_parser DEFINITION
  PUBLIC
  FINAL
  CREATE PUBLIC.

  PUBLIC SECTION.
    "! Read a complete data file
    CLASS-METHODS parse_file
      IMPORTING
        !iv_data          TYPE xstring
        !iv_mode          TYPE c DEFAULT zcl_trqv_lzh_decompressor=>c_mode-auto
      RETURNING
        VALUE(rs_request) TYPE zif_trqv_types=>ty_request
      RAISING
        zcx_trqv_error.

    "! Feed the next part of the decompressed record stream
    METHODS feed
      IMPORTING
        !iv_chunk TYPE xstring
      RAISING
        zcx_trqv_error.

    "! End of stream: check completeness, link objects with E071
    METHODS finish
      RETURNING
        VALUE(rs_request) TYPE zif_trqv_types=>ty_request
      RAISING
        zcx_trqv_error.

    "! Decode a row of a catalog (public for tests)
    METHODS decode_row
      IMPORTING
        !is_catalog      TYPE zif_trqv_types=>ty_catalog
        !iv_line         TYPE xstring
      RETURNING
        VALUE(rt_values) TYPE zif_trqv_types=>ty_values
      RAISING
        zcx_trqv_error.

    "! Value of a field in a value list
    CLASS-METHODS get_value
      IMPORTING
        !it_values      TYPE zif_trqv_types=>ty_values
        !iv_name        TYPE string
      RETURNING
        VALUE(rv_value) TYPE string.

    CLASS-METHODS decode_packed
      IMPORTING
        !iv_data        TYPE xstring
      RETURNING
        VALUE(rv_value) TYPE string.

    CLASS-METHODS decode_int2
      IMPORTING
        !iv_data        TYPE xstring
      RETURNING
        VALUE(rv_value) TYPE i.

    CLASS-METHODS decode_float
      IMPORTING
        !iv_data        TYPE xstring
      RETURNING
        VALUE(rv_value) TYPE f.

  PROTECTED SECTION.
  PRIVATE SECTION.
    CONSTANTS:
      BEGIN OF c_id,
        comment     TYPE x LENGTH 2 VALUE '202A',
        header      TYPE x LENGTH 2 VALUE '2046',
        catalog     TYPE x LENGTH 2 VALUE '204E',
        blank       TYPE x LENGTH 2 VALUE '2020',
        end         TYPE x LENGTH 2 VALUE '2045',
        section     TYPE x LENGTH 2 VALUE '2048',
        fragment    TYPE x LENGTH 2 VALUE '4620',
        str_begin   TYPE x LENGTH 2 VALUE '2053',
        str_frag_u  TYPE x LENGTH 2 VALUE '4655',
        str_frag_r  TYPE x LENGTH 2 VALUE '4652',
        str_end_u   TYPE x LENGTH 2 VALUE '2055',
        str_end_r   TYPE x LENGTH 2 VALUE '2052',
        object      TYPE x LENGTH 2 VALUE '2043',
        tadir       TYPE x LENGTH 2 VALUE '2041',
        object_end  TYPE x LENGTH 2 VALUE '2044',
        data_end    TYPE x LENGTH 2 VALUE '205A',
      END OF c_id.

    TYPES:
      BEGIN OF ty_pending,
        name TYPE string,
        type TYPE c LENGTH 1,
      END OF ty_pending,
      ty_pendings TYPE STANDARD TABLE OF ty_pending WITH DEFAULT KEY.

    DATA ms_request TYPE zif_trqv_types=>ty_request.
    DATA mv_buffer TYPE xstring.
    DATA mv_pos TYPE i.
    DATA mv_end_seen TYPE abap_bool.
    DATA mv_in_catalog TYPE abap_bool.
    DATA ms_catalog TYPE zif_trqv_types=>ty_catalog.
    DATA mr_section TYPE REF TO zif_trqv_types=>ty_section.
    DATA mr_object TYPE REF TO zif_trqv_types=>ty_object.
    DATA mr_last_row TYPE REF TO zif_trqv_types=>ty_row.
    DATA mt_pending TYPE ty_pendings.
    DATA mv_line_buffer TYPE xstring.
    DATA mv_string_buffer TYPE xstring.
    DATA mv_seen_object TYPE abap_bool.
    DATA mo_conv_ascii TYPE REF TO cl_abap_conv_in_ce.
    DATA mo_conv_text TYPE REF TO cl_abap_conv_in_ce.
    DATA mv_nul TYPE c LENGTH 1.

    METHODS process_record
      IMPORTING
        !iv_id      TYPE x
        !iv_payload TYPE xstring
      RAISING
        zcx_trqv_error.
    METHODS process_line
      IMPORTING
        !iv_line TYPE xstring
      RAISING
        zcx_trqv_error.
    METHODS catalog_field
      IMPORTING
        !iv_payload TYPE xstring.
    METHODS open_section
      IMPORTING
        !iv_payload TYPE xstring.
    METHODS open_object
      IMPORTING
        !iv_payload TYPE xstring
      RAISING
        zcx_trqv_error.
    METHODS close_section.
    METHODS close_object.
    METHODS finish_string
      IMPORTING
        !iv_is_raw TYPE abap_bool
      RAISING
        zcx_trqv_error.
    METHODS link_e071.
    METHODS ascii
      IMPORTING
        !iv_data       TYPE xstring
      RETURNING
        VALUE(rv_text) TYPE string.
    METHODS text
      IMPORTING
        !iv_data       TYPE xstring
      RETURNING
        VALUE(rv_text) TYPE string
      RAISING
        zcx_trqv_error.
    METHODS determine_encoding
      IMPORTING
        !iv_sample TYPE xstring
      RAISING
        zcx_trqv_error.
    METHODS rstrip
      IMPORTING
        !iv_text       TYPE string
      RETURNING
        VALUE(rv_text) TYPE string.
    CLASS-METHODS last_word
      IMPORTING
        !iv_text       TYPE string
      RETURNING
        VALUE(rv_word) TYPE string.
    CLASS-METHODS substr_safe
      IMPORTING
        !iv_text       TYPE string
        !iv_offset     TYPE i
        !iv_length     TYPE i DEFAULT -1
      RETURNING
        VALUE(rv_text) TYPE string.
    CLASS-METHODS to_int
      IMPORTING
        !iv_text        TYPE string
      RETURNING
        VALUE(rv_value) TYPE i.
ENDCLASS.



CLASS zcl_trqv_parser IMPLEMENTATION.


  METHOD parse_file.
    DATA lo_parser TYPE REF TO zcl_trqv_parser.
    DATA lo_stream TYPE REF TO zcl_trqv_data_stream.
    DATA lo_decompressor TYPE REF TO zcl_trqv_lzh_decompressor.
    DATA lv_block TYPE xstring.

    CREATE OBJECT lo_decompressor EXPORTING iv_mode = iv_mode.
    CREATE OBJECT lo_stream
      EXPORTING
        iv_file         = iv_data
        io_decompressor = lo_decompressor.
    CREATE OBJECT lo_parser.

    DO.
      lv_block = lo_stream->next_block( ).
      IF lv_block IS INITIAL.
        EXIT.
      ENDIF.
      lo_parser->feed( lv_block ).
    ENDDO.

    rs_request = lo_parser->finish( ).
    rs_request-statistics-blocks = lo_stream->mv_blocks.
    rs_request-statistics-bytes_packed = lo_stream->mv_bytes_packed.
    rs_request-statistics-bytes_unpacked = lo_stream->mv_bytes_unpacked.
    rs_request-statistics-gzip_blocks = lo_decompressor->mv_used_gzip.
    rs_request-statistics-own_blocks = lo_decompressor->mv_used_own.
  ENDMETHOD.


  METHOD feed.
    DATA lv_avail TYPE i.
    DATA lv_len TYPE i.
    DATA lv_offset TYPE i.
    DATA lv_id TYPE x LENGTH 2.
    DATA lv_payload TYPE xstring.
    DATA lv_payload_len TYPE i.
    DATA lv_rest TYPE xstring.

    IF mv_end_seen = abap_true.
      RETURN.
    ENDIF.

    IF mv_pos > 0.
      lv_rest = mv_buffer+mv_pos.
      CONCATENATE lv_rest iv_chunk INTO mv_buffer IN BYTE MODE.
    ELSE.
      CONCATENATE mv_buffer iv_chunk INTO mv_buffer IN BYTE MODE.
    ENDIF.
    mv_pos = 0.

    WHILE mv_end_seen = abap_false.
      lv_avail = xstrlen( mv_buffer ) - mv_pos.
      IF lv_avail < 4.
        EXIT.
      ENDIF.
      lv_len = zcl_trqv_data_stream=>read_int4_be( iv_data = mv_buffer iv_offset = mv_pos ).
      IF lv_len < 6.
        zcx_trqv_error=>raise( iv_reason = zcx_trqv_error=>c_reason-unknown_format
                               iv_text   = |Invalid record length { lv_len } after record { ms_request-statistics-records }| ).
      ENDIF.
      IF lv_avail < lv_len.
        EXIT.
      ENDIF.

      lv_offset = mv_pos + 4.
      lv_id = mv_buffer+lv_offset(2).
      lv_offset = mv_pos + 6.
      lv_payload_len = lv_len - 6.
      lv_payload = mv_buffer+lv_offset(lv_payload_len).
      ms_request-statistics-records = ms_request-statistics-records + 1.
      process_record( iv_id = lv_id iv_payload = lv_payload ).
      mv_pos = mv_pos + lv_len.
    ENDWHILE.
  ENDMETHOD.


  METHOD process_record.
    DATA lv_text TYPE string.
    DATA lv_line TYPE xstring.
    DATA lv_unknown TYPE string.
    FIELD-SYMBOLS <ls_catalog> TYPE zif_trqv_types=>ty_catalog.

    CASE iv_id.
      WHEN c_id-comment.
        IF mv_seen_object = abap_false.
          lv_text = condense( ascii( iv_payload ) ).
          IF lv_text IS NOT INITIAL
              AND lv_text NS 'dbtabpos'
              AND lv_text NS 'gsr:'
              AND lv_text NS 'COMMIT'.
            APPEND lv_text TO ms_request-comments.
          ENDIF.
        ENDIF.

      WHEN c_id-header.
        APPEND rstrip( ascii( iv_payload ) ) TO ms_request-header_lines.

      WHEN c_id-catalog.
        CLEAR ms_catalog.
        mv_in_catalog = abap_true.
        IF xstrlen( iv_payload ) > 38.
          lv_line = iv_payload(38).
        ELSE.
          lv_line = iv_payload.
        ENDIF.
        ms_catalog-tabname = last_word( ascii( lv_line ) ).

      WHEN c_id-blank.
        IF mv_in_catalog = abap_true.
          catalog_field( iv_payload ).
        ELSE.
          CONCATENATE mv_line_buffer iv_payload INTO lv_line IN BYTE MODE.
          CLEAR mv_line_buffer.
          process_line( lv_line ).
        ENDIF.

      WHEN c_id-end.
        IF mv_in_catalog = abap_true.
          mv_in_catalog = abap_false.
          READ TABLE ms_request-catalogs ASSIGNING <ls_catalog> WITH TABLE KEY tabname = ms_catalog-tabname.
          IF sy-subrc = 0.
            <ls_catalog> = ms_catalog.
          ELSE.
            INSERT ms_catalog INTO TABLE ms_request-catalogs.
          ENDIF.
        ELSE.
          close_section( ).
        ENDIF.

      WHEN c_id-section.
        open_section( iv_payload ).

      WHEN c_id-fragment.
        CONCATENATE mv_line_buffer iv_payload INTO mv_line_buffer IN BYTE MODE.

      WHEN c_id-str_begin.
        CLEAR mv_string_buffer.

      WHEN c_id-str_frag_u OR c_id-str_frag_r.
        CONCATENATE mv_string_buffer iv_payload INTO mv_string_buffer IN BYTE MODE.

      WHEN c_id-str_end_u.
        CONCATENATE mv_string_buffer iv_payload INTO mv_string_buffer IN BYTE MODE.
        finish_string( abap_false ).

      WHEN c_id-str_end_r.
        CONCATENATE mv_string_buffer iv_payload INTO mv_string_buffer IN BYTE MODE.
        finish_string( abap_true ).

      WHEN c_id-object.
        close_section( ).
        close_object( ).
        open_object( iv_payload ).

      WHEN c_id-tadir.
        IF mr_object IS BOUND.
          READ TABLE ms_request-catalogs ASSIGNING <ls_catalog> WITH TABLE KEY tabname = `TADIR`.
          IF sy-subrc = 0 AND xstrlen( iv_payload ) = <ls_catalog>-row_len.
            mr_object->tadir = decode_row( is_catalog = <ls_catalog> iv_line = iv_payload ).
          ENDIF.
        ENDIF.

      WHEN c_id-object_end.
        close_section( ).
        close_object( ).

      WHEN c_id-data_end.
        close_section( ).
        close_object( ).
        mv_end_seen = abap_true.

      WHEN OTHERS.
        ms_request-statistics-unknown = ms_request-statistics-unknown + 1.
        lv_unknown = |'{ ascii( CONV #( iv_id ) ) }'|.
        IF ms_request-statistics-unknown_ids NS lv_unknown.
          IF ms_request-statistics-unknown_ids IS INITIAL.
            ms_request-statistics-unknown_ids = lv_unknown.
          ELSE.
            ms_request-statistics-unknown_ids = |{ ms_request-statistics-unknown_ids } { lv_unknown }|.
          ENDIF.
        ENDIF.
    ENDCASE.
  ENDMETHOD.


  METHOD catalog_field.
    DATA ls_field TYPE zif_trqv_types=>ty_field.
    DATA lv_text TYPE string.
    DATA lv_len_text TYPE string.

    lv_text = ascii( iv_payload ).
    IF substr_safe( iv_text = lv_text iv_offset = 0 iv_length = 1 ) = `X`.
      ls_field-is_key = abap_true.
    ENDIF.
    ls_field-type = substr_safe( iv_text = lv_text iv_offset = 1 iv_length = 1 ).
    lv_len_text = condense( substr_safe( iv_text = lv_text iv_offset = 2 iv_length = 6 ) ).
    ls_field-length = to_int( lv_len_text ).
    ls_field-name = condense( substr_safe( iv_text = lv_text iv_offset = 8 ) ).
    ls_field-offset = ms_catalog-row_len.
    ms_catalog-row_len = ms_catalog-row_len + ls_field-length.
    IF ls_field-type = 'U' OR ls_field-type = 'R'.
      ms_catalog-has_strs = abap_true.
    ENDIF.
    APPEND ls_field TO ms_catalog-fields.
  ENDMETHOD.


  METHOD open_section.
    DATA ls_section TYPE zif_trqv_types=>ty_section.
    DATA lv_text TYPE string.
    DATA lv_tabpart TYPE string.
    DATA lt_words TYPE string_table.

    close_section( ).
    CLEAR mv_line_buffer.

    lv_text = ascii( iv_payload ).
    lv_tabpart = condense( substr_safe( iv_text = lv_text iv_offset = 0 iv_length = 38 ) ).
    SPLIT lv_tabpart AT space INTO TABLE lt_words.
    DELETE lt_words WHERE table_line IS INITIAL.
    ls_section-tabname = last_word( lv_tabpart ).
    IF lines( lt_words ) > 1.
      ls_section-tabclass = lt_words[ 1 ].
    ENDIF.
    ls_section-mode = condense( substr_safe( iv_text = lv_text iv_offset = 40 iv_length = 4 ) ).
    ls_section-selkey = condense( substr_safe( iv_text = lv_text iv_offset = 48 ) ).
    IF ls_section-mode CP 'DEL*'.
      ls_section-is_delete = abap_true.
    ENDIF.

    IF mr_object IS BOUND.
      APPEND ls_section TO mr_object->sections REFERENCE INTO mr_section.
    ELSE.
      APPEND ls_section TO ms_request-header_sections REFERENCE INTO mr_section.
    ENDIF.
  ENDMETHOD.


  METHOD open_object.
    DATA lv_text TYPE string.

    mv_seen_object = abap_true.
    IF mo_conv_text IS NOT BOUND.
      determine_encoding( iv_payload ).
    ENDIF.
    lv_text = text( iv_payload ).

    CREATE DATA mr_object.
    mr_object->has_data = abap_true.
    mr_object->trkorr = condense( substr_safe( iv_text = lv_text iv_offset = 0 iv_length = 20 ) ).
    mr_object->pos = to_int( condense( substr_safe( iv_text = lv_text iv_offset = 20 iv_length = 6 ) ) ).
    mr_object->pgmid = condense( substr_safe( iv_text = lv_text iv_offset = 26 iv_length = 4 ) ).
    mr_object->object = condense( substr_safe( iv_text = lv_text iv_offset = 30 iv_length = 4 ) ).
    mr_object->obj_name = condense( substr_safe( iv_text = lv_text iv_offset = 34 ) ).
  ENDMETHOD.


  METHOD close_section.
    CLEAR: mr_section, mr_last_row, mt_pending, mv_line_buffer.
  ENDMETHOD.


  METHOD close_object.
    IF mr_object IS BOUND.
      APPEND mr_object->* TO ms_request-objects.
      CLEAR mr_object.
    ENDIF.
  ENDMETHOD.


  METHOD process_line.
    DATA ls_row TYPE zif_trqv_types=>ty_row.
    DATA ls_pending TYPE ty_pending.
    FIELD-SYMBOLS <ls_catalog> TYPE zif_trqv_types=>ty_catalog.
    FIELD-SYMBOLS <ls_field> TYPE zif_trqv_types=>ty_field.

    IF mr_section IS NOT BOUND.
      RETURN.
    ENDIF.

    READ TABLE ms_request-catalogs ASSIGNING <ls_catalog> WITH TABLE KEY tabname = mr_section->tabname.
    IF sy-subrc = 0 AND xstrlen( iv_line ) = <ls_catalog>-row_len.
      ls_row-values = decode_row( is_catalog = <ls_catalog> iv_line = iv_line ).
      APPEND ls_row TO mr_section->rows REFERENCE INTO mr_last_row.
      CLEAR mt_pending.
      IF <ls_catalog>-has_strs = abap_true.
        LOOP AT <ls_catalog>-fields ASSIGNING <ls_field> WHERE type = 'U' OR type = 'R'.
          ls_pending-name = <ls_field>-name.
          ls_pending-type = <ls_field>-type.
          APPEND ls_pending TO mt_pending.
        ENDLOOP.
      ENDIF.
    ELSEIF sy-subrc = 0.
      " key pattern (delete and selection sections)
      APPEND rstrip( text( iv_line ) ) TO mr_section->patterns.
    ELSE.
      " no catalog, e.g. ABAPREADREPOS
      APPEND rstrip( text( iv_line ) ) TO mr_section->raw_lines.
    ENDIF.
  ENDMETHOD.


  METHOD finish_string.
    DATA ls_pending TYPE ty_pending.
    FIELD-SYMBOLS <ls_value> TYPE zif_trqv_types=>ty_value.

    IF mr_last_row IS NOT BOUND OR mt_pending IS INITIAL.
      CLEAR mv_string_buffer.
      RETURN.
    ENDIF.

    READ TABLE mt_pending INTO ls_pending INDEX 1.
    DELETE mt_pending INDEX 1.
    READ TABLE mr_last_row->values ASSIGNING <ls_value> WITH KEY name = ls_pending-name.
    IF sy-subrc = 0.
      IF iv_is_raw = abap_true OR ls_pending-type = 'R'.
        <ls_value>-value = |({ xstrlen( mv_string_buffer ) } bytes)|.
      ELSE.
        <ls_value>-value = text( mv_string_buffer ).
      ENDIF.
    ENDIF.
    CLEAR mv_string_buffer.
  ENDMETHOD.


  METHOD decode_row.
    DATA ls_value TYPE zif_trqv_types=>ty_value.
    DATA lv_piece TYPE xstring.
    DATA lv_len TYPE i.
    DATA lv_x4 TYPE x LENGTH 4.
    DATA lv_x1 TYPE x LENGTH 1.
    DATA lv_int TYPE i.
    DATA lv_float TYPE f.
    FIELD-SYMBOLS <ls_field> TYPE zif_trqv_types=>ty_field.

    IF mo_conv_text IS NOT BOUND.
      determine_encoding( iv_line ).
    ENDIF.

    lv_len = xstrlen( iv_line ).
    LOOP AT is_catalog-fields ASSIGNING <ls_field>.
      IF <ls_field>-type = 'A'.
        CONTINUE.
      ENDIF.
      CLEAR ls_value.
      ls_value-name = <ls_field>-name.
      IF <ls_field>-offset + <ls_field>-length > lv_len OR <ls_field>-length <= 0.
        APPEND ls_value TO rt_values.
        CONTINUE.
      ENDIF.
      lv_piece = iv_line+<ls_field>-offset(<ls_field>-length).

      CASE <ls_field>-type.
        WHEN 'I'.
          IF <ls_field>-length = 4.
            lv_x4 = lv_piece.
            lv_int = lv_x4.
            ls_value-value = |{ lv_int }|.
          ELSE.
            ls_value-value = lv_piece.
          ENDIF.
        WHEN 'S'.
          IF <ls_field>-length = 2.
            ls_value-value = |{ decode_int2( lv_piece ) }|.
          ELSE.
            ls_value-value = lv_piece.
          ENDIF.
        WHEN 'B'.
          IF <ls_field>-length = 1.
            lv_x1 = lv_piece.
            lv_int = lv_x1.
            ls_value-value = |{ lv_int }|.
          ELSE.
            ls_value-value = lv_piece.
          ENDIF.
        WHEN 'F'.
          IF <ls_field>-length = 8.
            lv_float = decode_float( lv_piece ).
            ls_value-value = |{ lv_float STYLE = SIMPLE }|.
          ELSE.
            ls_value-value = lv_piece.
          ENDIF.
        WHEN 'P'.
          ls_value-value = decode_packed( lv_piece ).
        WHEN 'X'.
          ls_value-value = lv_piece.
        WHEN 'U' OR 'R'.
          " placeholder, content follows as string records
          CLEAR ls_value-value.
        WHEN OTHERS.
          ls_value-value = rstrip( text( lv_piece ) ).
      ENDCASE.
      APPEND ls_value TO rt_values.
    ENDLOOP.
  ENDMETHOD.


  METHOD decode_packed.
    " BCD as ABAP type P: last nibble = sign (B, D = negative)
    DATA lv_hex TYPE string.
    DATA lv_len TYPE i.
    DATA lv_sign TYPE string.
    DATA lv_digits TYPE string.

    lv_hex = iv_data.
    lv_len = strlen( lv_hex ).
    IF lv_len = 0.
      RETURN.
    ENDIF.
    lv_sign = substring( val = lv_hex off = lv_len - 1 len = 1 ).
    IF lv_len > 1.
      lv_digits = substring( val = lv_hex off = 0 len = lv_len - 1 ).
    ENDIF.
    IF lv_digits CN '0123456789' AND lv_digits IS NOT INITIAL.
      rv_value = lv_hex.
      RETURN.
    ENDIF.
    SHIFT lv_digits LEFT DELETING LEADING '0'.
    IF lv_digits IS INITIAL.
      lv_digits = `0`.
    ENDIF.
    IF ( lv_sign = `D` OR lv_sign = `B` ) AND lv_digits <> `0`.
      rv_value = |-{ lv_digits }|.
    ELSE.
      rv_value = lv_digits.
    ENDIF.
  ENDMETHOD.


  METHOD decode_int2.
    DATA lv_x2 TYPE x LENGTH 2.

    lv_x2 = iv_data.
    rv_value = lv_x2.
    IF rv_value >= 32768.
      rv_value = rv_value - 65536.
    ENDIF.
  ENDMETHOD.


  METHOD decode_float.
    " IEEE 754, big endian in the file
    DATA lv_x8 TYPE x LENGTH 8.
    DATA lv_native TYPE x LENGTH 8.
    DATA lv_from TYPE i.
    DATA lv_to TYPE i.
    FIELD-SYMBOLS <lv_x> TYPE x.

    lv_x8 = iv_data.
    IF cl_abap_char_utilities=>endian = 'L'.
      DO 8 TIMES.
        lv_from = sy-index - 1.
        lv_to = 8 - sy-index.
        lv_native+lv_to(1) = lv_x8+lv_from(1).
      ENDDO.
    ELSE.
      lv_native = lv_x8.
    ENDIF.
    ASSIGN rv_value TO <lv_x> CASTING.
    <lv_x> = lv_native.
  ENDMETHOD.


  METHOD finish.
    IF mv_end_seen = abap_false.
      IF xstrlen( mv_buffer ) - mv_pos > 0.
        zcx_trqv_error=>raise( iv_reason = zcx_trqv_error=>c_reason-truncated
                               iv_text   = |File is truncated: incomplete record at the end ({ xstrlen( mv_buffer ) - mv_pos } bytes)| ).
      ENDIF.
      zcx_trqv_error=>raise( iv_reason = zcx_trqv_error=>c_reason-truncated
                             iv_text   = `File is truncated: end record " Z" missing` ).
    ENDIF.

    close_section( ).
    close_object( ).
    link_e071( ).

    ms_request-statistics-catalogs = lines( ms_request-catalogs ).
    IF mo_conv_text IS BOUND.
      " encoding was determined
    ELSE.
      ms_request-encoding = zif_trqv_types=>c_encoding-utf16le.
    ENDIF.
    rs_request = ms_request.
  ENDMETHOD.


  METHOD link_e071.
    DATA ls_object TYPE zif_trqv_types=>ty_object.
    DATA lv_pos TYPE i.
    FIELD-SYMBOLS <ls_section> TYPE zif_trqv_types=>ty_section.
    FIELD-SYMBOLS <ls_row> TYPE zif_trqv_types=>ty_row.
    FIELD-SYMBOLS <ls_object> TYPE zif_trqv_types=>ty_object.

    LOOP AT ms_request-header_sections ASSIGNING <ls_section> WHERE tabname = `E071`.
      LOOP AT <ls_section>-rows ASSIGNING <ls_row>.
        lv_pos = to_int( get_value( it_values = <ls_row>-values iv_name = `AS4POS` ) ).
        READ TABLE ms_request-objects ASSIGNING <ls_object> WITH KEY pos = lv_pos.
        IF sy-subrc = 0 AND <ls_object>-e071 IS INITIAL.
          <ls_object>-e071 = <ls_row>-values.
          <ls_object>-objfunc = get_value( it_values = <ls_row>-values iv_name = `OBJFUNC` ).
        ELSE.
          " E071 entry without own object (deletion, CORR, keys only)
          CLEAR ls_object.
          ls_object-pos = lv_pos.
          ls_object-trkorr = get_value( it_values = <ls_row>-values iv_name = `TRKORR` ).
          ls_object-pgmid = get_value( it_values = <ls_row>-values iv_name = `PGMID` ).
          ls_object-object = get_value( it_values = <ls_row>-values iv_name = `OBJECT` ).
          ls_object-obj_name = get_value( it_values = <ls_row>-values iv_name = `OBJ_NAME` ).
          ls_object-objfunc = get_value( it_values = <ls_row>-values iv_name = `OBJFUNC` ).
          ls_object-e071 = <ls_row>-values.
          APPEND ls_object TO ms_request-objects.
        ENDIF.
      ENDLOOP.
    ENDLOOP.

    SORT ms_request-objects BY pos.

    " request number
    LOOP AT ms_request-header_sections ASSIGNING <ls_section> WHERE tabname = `E070`.
      LOOP AT <ls_section>-rows ASSIGNING <ls_row>.
        ms_request-trkorr = get_value( it_values = <ls_row>-values iv_name = `TRKORR` ).
        EXIT.
      ENDLOOP.
      IF ms_request-trkorr IS NOT INITIAL.
        EXIT.
      ENDIF.
    ENDLOOP.
    IF ms_request-trkorr IS INITIAL.
      READ TABLE ms_request-objects INTO ls_object INDEX 1.
      IF sy-subrc = 0.
        ms_request-trkorr = ls_object-trkorr.
      ENDIF.
    ENDIF.
  ENDMETHOD.


  METHOD ascii.
    DATA lv_bytes TYPE xstring.

    IF iv_data IS INITIAL.
      RETURN.
    ENDIF.
    IF mo_conv_ascii IS NOT BOUND.
      mo_conv_ascii = cl_abap_conv_in_ce=>create( encoding = '1100' ignore_cerr = abap_true replacement = '#' ).
    ENDIF.
    lv_bytes = iv_data.
    REPLACE ALL OCCURRENCES OF CONV xstring( '00' ) IN lv_bytes WITH CONV xstring( '20' ) IN BYTE MODE.
    TRY.
        mo_conv_ascii->convert( EXPORTING input = lv_bytes IMPORTING data = rv_text ).
      CATCH cx_root ##CATCH_ALL.
        rv_text = iv_data.
    ENDTRY.
  ENDMETHOD.


  METHOD text.
    IF iv_data IS INITIAL.
      RETURN.
    ENDIF.
    IF mo_conv_text IS NOT BOUND.
      determine_encoding( iv_data ).
    ENDIF.
    TRY.
        mo_conv_text->convert( EXPORTING input = iv_data IMPORTING data = rv_text ).
      CATCH cx_root ##CATCH_ALL.
        rv_text = iv_data.
    ENDTRY.
  ENDMETHOD.


  METHOD determine_encoding.
    DATA lv_codepage TYPE abap_encoding.
    DATA lv_b0 TYPE x LENGTH 1.
    DATA lv_b1 TYPE x LENGTH 1.
    DATA lv_trkorr_len TYPE i VALUE -1.
    FIELD-SYMBOLS <ls_catalog> TYPE zif_trqv_types=>ty_catalog.
    FIELD-SYMBOLS <ls_field> TYPE zif_trqv_types=>ty_field.

    READ TABLE ms_request-catalogs ASSIGNING <ls_catalog> WITH TABLE KEY tabname = `E070`.
    IF sy-subrc = 0.
      READ TABLE <ls_catalog>-fields ASSIGNING <ls_field> WITH KEY name = `TRKORR`.
      IF sy-subrc = 0.
        lv_trkorr_len = <ls_field>-length.
      ENDIF.
    ENDIF.

    IF lv_trkorr_len = 20.
      " non-Unicode system, codepage 1252 assumed (not tested)
      ms_request-encoding = zif_trqv_types=>c_encoding-cp1252.
      lv_codepage = '1160'.
    ELSE.
      IF xstrlen( iv_sample ) >= 2.
        lv_b0 = iv_sample(1).
        lv_b1 = iv_sample+1(1).
      ENDIF.
      IF lv_b0 = '00' AND lv_b1 <> '00'.
        ms_request-encoding = zif_trqv_types=>c_encoding-utf16be.
        lv_codepage = '4102'.
      ELSE.
        ms_request-encoding = zif_trqv_types=>c_encoding-utf16le.
        lv_codepage = '4103'.
      ENDIF.
    ENDIF.

    TRY.
        mo_conv_text = cl_abap_conv_in_ce=>create( encoding = lv_codepage ignore_cerr = abap_true replacement = '#' ).
      CATCH cx_root INTO DATA(lx_error) ##CATCH_ALL.
        zcx_trqv_error=>raise( iv_text     = |Codepage { lv_codepage } not available|
                               ix_previous = lx_error ).
    ENDTRY.
  ENDMETHOD.


  METHOD rstrip.
    " remove trailing spaces and NUL characters
    DATA lv_len TYPE i.
    DATA lv_char TYPE string.

    rv_text = iv_text.
    IF mv_nul IS INITIAL.
      mv_nul = cl_abap_conv_in_ce=>uccp( '0000' ).
    ENDIF.
    lv_len = strlen( rv_text ).
    WHILE lv_len > 0.
      lv_char = substring( val = rv_text off = lv_len - 1 len = 1 ).
      IF lv_char = ` ` OR lv_char = mv_nul OR lv_char = space.
        lv_len = lv_len - 1.
      ELSE.
        EXIT.
      ENDIF.
    ENDWHILE.
    rv_text = substring( val = rv_text off = 0 len = lv_len ).
  ENDMETHOD.


  METHOD last_word.
    DATA lt_words TYPE string_table.

    SPLIT condense( iv_text ) AT space INTO TABLE lt_words.
    DELETE lt_words WHERE table_line IS INITIAL.
    IF lt_words IS NOT INITIAL.
      rv_word = lt_words[ lines( lt_words ) ].
    ENDIF.
  ENDMETHOD.


  METHOD substr_safe.
    DATA lv_len TYPE i.

    lv_len = strlen( iv_text ).
    IF iv_offset >= lv_len.
      RETURN.
    ENDIF.
    IF iv_length < 0 OR iv_offset + iv_length > lv_len.
      rv_text = substring( val = iv_text off = iv_offset ).
    ELSE.
      rv_text = substring( val = iv_text off = iv_offset len = iv_length ).
    ENDIF.
  ENDMETHOD.


  METHOD to_int.
    DATA lv_text TYPE string.

    lv_text = condense( iv_text ).
    IF lv_text IS INITIAL OR lv_text CN '0123456789-'.
      RETURN.
    ENDIF.
    TRY.
        rv_value = lv_text.
      CATCH cx_sy_conversion_error.
        rv_value = 0.
    ENDTRY.
  ENDMETHOD.


  METHOD get_value.
    FIELD-SYMBOLS <ls_value> TYPE zif_trqv_types=>ty_value.

    READ TABLE it_values ASSIGNING <ls_value> WITH KEY name = iv_name.
    IF sy-subrc = 0.
      rv_value = <ls_value>-value.
    ENDIF.
  ENDMETHOD.
ENDCLASS.
