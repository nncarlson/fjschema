! SPDX-License-Identifier: MIT

program reader_test
  use fjschema
  use fyajl_parser_type, only: FYAJL_STOP_AFTER_DOCUMENT
  implicit none
  integer, parameter :: extensions = iany([JSON_ALLOW_COMMENTS, JSON_ALLOW_BANG_COMMENTS, &
      JSON_ALLOW_TRAILING_COMMAS, JSON_ALLOW_LEADING_DECIMAL_POINT])
  character(*), parameter :: filename = 'fjschema-reader-test.json'
  character(*), parameter :: input = '/* input */ [.5, ! first'//new_line('a')//'-.5,] // end'
  type(json_document) :: doc
  type(schema_registry) :: registry
  type(compiled_schema) :: schema
  type(validation_result) :: result
  character(:), allocatable :: errmsg
  integer :: unit

  call registry%register('rule', '{"const":[0.5,-0.5]}', errmsg)
  if (allocated(errmsg)) error stop errmsg
  call schema%from_registry(registry, 'rule', errmsg)
  if (allocated(errmsg)) error stop errmsg
  call registry%register('other', '/* comment */ true', errmsg)
  if (.not.allocated(errmsg)) error stop 'Registry accepted comments'

  call check_flag('true // comment', JSON_ALLOW_COMMENTS)
  call check_flag('/* comment */ true', JSON_ALLOW_COMMENTS)
  call check_flag('true ! comment', JSON_ALLOW_BANG_COMMENTS)
  call check_flag('[1,]', JSON_ALLOW_TRAILING_COMMAS)
  call check_flag('{"x":1,}', JSON_ALLOW_TRAILING_COMMAS)
  call check_flag('-.5e-1', JSON_ALLOW_LEADING_DECIMAL_POINT)

  call json_from_string(input, doc, errmsg, options=extensions)
  call expect_values()
  ! Reject even valid fYAJL options outside the public syntax flags.
  call json_from_string('true', doc, errmsg, ior(JSON_ALLOW_COMMENTS, FYAJL_STOP_AFTER_DOCUMENT))
  call expect_empty()
  call json_from_string('true', doc, errmsg, options=0)
  if (allocated(errmsg)) error stop errmsg
  call json_from_string('true false', doc, errmsg, extensions)
  call expect_empty()
  call json_from_string('{"x":0,"x":1}', doc, errmsg, extensions)
  call expect_empty()

  open(newunit=unit, file=filename, status='new', action='write')
  write(unit,'(a)') input
  close(unit)
  call json_from_file(filename, doc, errmsg, extensions)
  call expect_values()
  call json_from_file(filename, doc, errmsg)
  call expect_empty()
  call json_from_file(filename, doc, errmsg, options=not(extensions))
  open(newunit=unit, file=filename, status='old')
  close(unit, status='delete')
  if (.not.allocated(errmsg)) error stop 'Expected unsupported option error'
  if (index(errmsg, 'option') == 0) error stop errmsg
  call expect_empty()

contains

  subroutine check_flag(text, flag)
    character(*), intent(in) :: text
    integer, intent(in) :: flag

    call json_from_string(text, doc, errmsg, flag)
    if (allocated(errmsg)) error stop errmsg
    call json_from_string(text, doc, errmsg)
    call expect_empty()
    call json_from_string(text, doc, errmsg, ieor(extensions, flag))
    call expect_empty()
  end subroutine

  subroutine expect_values()
    if (allocated(errmsg)) error stop errmsg
    call schema%validate(doc, result)
    if (.not.result%valid()) error stop result%message()
  end subroutine

  subroutine expect_empty()
    if (.not.allocated(errmsg)) error stop 'Expected a read error'
    call schema%validate(doc, result)
    if (.not.result%failed()) error stop 'Expected an empty document'
  end subroutine
end program
