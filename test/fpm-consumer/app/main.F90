! SPDX-License-Identifier: MIT

! An application depending only on fJSchema must also link its regex backend.
program consumer
  use fjschema, only: compiled_schema, json_document, json_from_string, validation_result
  implicit none
  type(compiled_schema) :: schema
  type(json_document) :: doc
  type(validation_result) :: result
  character(:), allocatable :: error

  call json_from_string('{"pattern":"^.$"}', doc, error)
  if (allocated(error)) error stop error
  call schema%compile(doc, error)
  if (allocated(error)) error stop error
  call json_from_string('"é"', doc, error)
  if (allocated(error)) error stop error
  call schema%validate(doc, result)
  if (.not.result%valid()) error stop result%message()
end program
