! SPDX-License-Identifier: MIT
program check_run
  use iso_fortran_env, only: error_unit
  use fjschema, only: compiled_schema, json_document, json_from_file, validation_result
  implicit none

  type(compiled_schema) :: schema
  character(:), allocatable :: error

  call schema%load('run.schema.json', error)
  if (allocated(error)) error stop error
  call check('run.json')
  call check('invalid.json')

contains
  subroutine check(filename)
    character(*), intent(in) :: filename
    type(json_document) :: input
    type(validation_result) :: result
    character(:), allocatable :: message

    call json_from_file(filename, input, message)
    if (allocated(message)) error stop message
    call schema%validate(input, result)
    if (result%failed()) error stop result%message(filename)
    if (.not. result%valid()) then
      write(error_unit, '(a)') result%message(filename)
      stop 1
    end if
  end subroutine
end program
