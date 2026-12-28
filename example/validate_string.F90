! SPDX-License-Identifier: MIT
program validate_string
  use fjschema, only: compiled_schema, json_document, json_from_string, validation_result
  implicit none
  type(compiled_schema) :: schema
  type(json_document) :: rule
  character(:), allocatable :: error

  ! Check just the time step, expressed as a JSON number.
  call json_from_string('{"type":"number","exclusiveMinimum":0}', rule, error)
  if (allocated(error)) error stop error
  call schema%compile(rule, error)
  if (allocated(error)) error stop error

  call check('0.01')
  call check('0')
  call check('0.02')

contains
  subroutine check(text)
    character(*), intent(in) :: text
    type(json_document) :: input
    type(validation_result) :: result
    character(:), allocatable :: message

    call json_from_string(text, input, message)
    if (allocated(message)) error stop message
    call schema%validate(input, result)
    if (result%failed()) error stop result%message(text)
    if (result%valid()) then
      print '(a)', 'Accepted time step '//text
    else
      print '(a)', result%message('dt = '//text)
    end if
  end subroutine
end program
