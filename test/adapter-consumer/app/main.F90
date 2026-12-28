! SPDX-License-Identifier: MIT

program consumer
  use fjschema, only: compiled_schema, json_document, json_from_string, validation_result
  use parameter_list_type, only: parameter_list
  use parameter_list_schema_adapter, only: parameter_list_instance
  implicit none
  type(parameter_list) :: params
  type(compiled_schema) :: schema
  type(json_document) :: doc
  type(validation_result) :: result
  character(:), allocatable :: error

  call json_from_string('{"required":["steps"],"properties":{"steps":{"minimum":1}}}', doc, error)
  if (allocated(error)) error stop error
  call schema%compile(doc, error)
  if (allocated(error)) error stop error
  call schema%validate(parameter_list_instance(params), result)
  if (result%valid() .or. result%failed()) error stop "Expected a missing member"
  call params%set('steps', 10)
  call schema%validate(parameter_list_instance(params), result)
  if (.not.result%valid()) error stop result%message()
end program
