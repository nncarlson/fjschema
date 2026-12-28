! SPDX-License-Identifier: MIT
program validate_registered_schema
  use fjschema, only: compiled_schema, schema_registry, json_document, json_from_file, validation_result
  implicit none
  type(schema_registry) :: registry
  type(compiled_schema) :: schema
  type(json_document) :: input
  type(validation_result) :: result
  character(:), allocatable :: error
  character(*), parameter :: filename = 'example/run.json'
  character(*), parameter :: root = 'models/run.json'

  ! The time step rule is shared with other models.
  call registry%register(root, &
    '{"type":"object","required":["steps","dt"],"properties":{'// &
    '"steps":{"type":"integer","minimum":1},'// &
    '"dt":{"$ref":"../rules/step.json"}},"additionalProperties":false}', error)
  if (allocated(error)) error stop error

  call registry%register('rules/step.json', &
    '{"type":"number","exclusiveMinimum":0}', error)
  if (allocated(error)) error stop error

  call schema%from_registry(registry, root, error)
  if (allocated(error)) error stop error
  call json_from_file(filename, input, error)
  if (allocated(error)) error stop error

  call schema%validate(input, result)
  if (.not. result%valid()) error stop result%message(filename)
  print '(a)', 'Run settings accepted.'
end program
