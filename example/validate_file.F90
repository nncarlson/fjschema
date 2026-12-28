! SPDX-License-Identifier: MIT
program validate_file
  use fjschema, only: compiled_schema, json_document, json_from_file, validation_result
  implicit none
  type(compiled_schema) :: schema
  type(json_document) :: input
  type(validation_result) :: result
  character(:), allocatable :: error
  character(*), parameter :: filename = 'example/run.json'

  call schema%load('example/run.schema.json', error)
  if (allocated(error)) error stop error

  call json_from_file(filename, input, error)
  if (allocated(error)) error stop error

  call schema%validate(input, result)
  if (.not. result%valid()) error stop result%message(filename)
  print '(a)', 'Run settings accepted.'
end program
