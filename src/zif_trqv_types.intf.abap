"! <p class="shorttext synchronized">TRQ viewer: model types</p>
"! Data model of a transport request read from its data file and cofile.
"! A data row is stored as a table of field name / value pairs.
INTERFACE zif_trqv_types PUBLIC.

  "! Field of a table catalog (record " N" ... " E")
  TYPES:
    BEGIN OF ty_field,
      name   TYPE string,
      type   TYPE c LENGTH 1,
      is_key TYPE abap_bool,
      length TYPE i,
      offset TYPE i,
    END OF ty_field,
    ty_fields TYPE STANDARD TABLE OF ty_field WITH DEFAULT KEY.

  TYPES:
    BEGIN OF ty_catalog,
      tabname  TYPE string,
      fields   TYPE ty_fields,
      row_len  TYPE i,
      has_strs TYPE abap_bool,
    END OF ty_catalog,
    ty_catalogs TYPE HASHED TABLE OF ty_catalog WITH UNIQUE KEY tabname.

  "! Decoded field value
  TYPES:
    BEGIN OF ty_value,
      name  TYPE string,
      value TYPE string,
    END OF ty_value,
    ty_values TYPE STANDARD TABLE OF ty_value WITH DEFAULT KEY.

  TYPES:
    BEGIN OF ty_row,
      values TYPE ty_values,
    END OF ty_row,
    ty_rows TYPE STANDARD TABLE OF ty_row WITH DEFAULT KEY.

  "! Table section (record " H" ... " E")
  TYPES:
    BEGIN OF ty_section,
      tabname   TYPE string,
      tabclass  TYPE string,
      mode      TYPE string,
      selkey    TYPE string,
      is_delete TYPE abap_bool,
      "! Rows matching the catalog row length
      rows      TYPE ty_rows,
      "! Key patterns (catalog exists, length differs)
      patterns  TYPE string_table,
      "! Raw lines (no catalog, e.g. ABAPREADREPOS)
      raw_lines TYPE string_table,
    END OF ty_section,
    ty_sections TYPE STANDARD TABLE OF ty_section WITH DEFAULT KEY.

  "! Object (record " C" ... " D") or E071 entry without own data
  TYPES:
    BEGIN OF ty_object,
      pos      TYPE i,
      trkorr   TYPE string,
      pgmid    TYPE string,
      object   TYPE string,
      obj_name TYPE string,
      objfunc  TYPE string,
      has_data TYPE abap_bool,
      tadir    TYPE ty_values,
      e071     TYPE ty_values,
      sections TYPE ty_sections,
    END OF ty_object,
    ty_objects TYPE STANDARD TABLE OF ty_object WITH DEFAULT KEY.

  TYPES:
    BEGIN OF ty_statistics,
      blocks         TYPE i,
      bytes_packed   TYPE i,
      bytes_unpacked TYPE i,
      records        TYPE i,
      catalogs       TYPE i,
      unknown        TYPE i,
      unknown_ids    TYPE string,
      "! blocks decompressed with CL_ABAP_GZIP / with own inflate
      gzip_blocks    TYPE i,
      own_blocks     TYPE i,
    END OF ty_statistics.

  "! Import step of the cofile
  TYPES:
    BEGIN OF ty_cofile_step,
      sid       TYPE string,
      step      TYPE string,
      step_text TYPE string,
      rc        TYPE string,
      timestamp TYPE string,
      rest      TYPE string,
    END OF ty_cofile_step,
    ty_cofile_steps TYPE STANDARD TABLE OF ty_cofile_step WITH DEFAULT KEY.

  TYPES:
    BEGIN OF ty_cofile,
      found  TYPE abap_bool,
      header TYPE string,
      steps  TYPE ty_cofile_steps,
    END OF ty_cofile.

  "! Complete transport request
  TYPES:
    BEGIN OF ty_request,
      trkorr          TYPE string,
      data_file       TYPE string,
      cofile_file     TYPE string,
      encoding        TYPE string,
      comments        TYPE string_table,
      header_lines    TYPE string_table,
      header_sections TYPE ty_sections,
      objects         TYPE ty_objects,
      catalogs        TYPE ty_catalogs,
      statistics      TYPE ty_statistics,
      cofile          TYPE ty_cofile,
    END OF ty_request.

  "! Prepared table for display (spec 5.5)
  TYPES:
    BEGIN OF ty_grid,
      title     TYPE string,
      columns   TYPE string_table,
      "! one string_table per row, same order as columns
      rows      TYPE STANDARD TABLE OF string_table WITH DEFAULT KEY,
      "! values equal in all rows: FIELD=value
      common    TYPE ty_values,
      single    TYPE abap_bool,
    END OF ty_grid.

  "! Source text unit (include, method, function module, CDS)
  TYPES:
    BEGIN OF ty_source,
      kind     TYPE string,
      name     TYPE string,
      include  TYPE string,
      filename TYPE string,
      lines    TYPE string_table,
    END OF ty_source,
    ty_sources TYPE STANDARD TABLE OF ty_source WITH DEFAULT KEY.

  CONSTANTS:
    BEGIN OF c_encoding,
      utf16le TYPE string VALUE 'UTF-16LE',
      utf16be TYPE string VALUE 'UTF-16BE',
      cp1252  TYPE string VALUE 'CP1252',
    END OF c_encoding.

ENDINTERFACE.
