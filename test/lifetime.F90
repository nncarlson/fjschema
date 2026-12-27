! SPDX-License-Identifier: MIT

program lifetime
  use fjschema
  implicit none

  ! Use local variables so that the tests exercise cleanup on scope exit.
  call schema_lifetime()
  call uncompiled_pattern()
  call pattern_lifetime()
  call document_lifetime()
  call long_array()

contains

  subroutine schema_lifetime()
    type(compiled_schema) :: schema,copy
    character(:), allocatable :: error
    type(validation_result) :: result, saved
    type(json_document) :: doc, empty
    character(:), allocatable :: msg

    call parse('{"type":["integer","null"]}',doc)
    call schema%compile(doc,error,source='memory')
    if (allocated(error)) error stop 2
    doc = empty
    call parse('true',doc)
    call schema%validate(doc,result)
    if (result%valid()) error stop 3
    if (result%failed() .or. index(result%message(),'memory#/type ') == 0) error stop 4
    call parse('3',doc)
    call schema%validate(doc,result)
    if (.not.result%valid() .or. result%failed() .or. len(result%message()) /= 0) error stop 5
    call parse('null',doc)
    call schema%compile(doc,error,source='bad')
    if (.not.allocated(error)) error stop 6
    call parse('3',doc)
    call schema%validate(doc,result)
    if (result%valid()) error stop 7
    if (.not.result%failed() .or. index(result%message(),'runtime/uncompiled') == 0) error stop 8

    call parse('{"enum":[{},{"k":[1,"x"]}],"const":{"k":[1,"x"]}}',doc)
    call schema%compile(doc,error,source='nested')
    if (allocated(error)) error stop 10
    doc = empty
    copy = schema
    call parse('false',doc)
    call schema%compile(doc,error,source='replacement')
    if (allocated(error)) error stop 11
    call parse('{"k":[1.0,"x"]}',doc)
    call copy%validate(doc,result)
    if (.not.result%valid()) error stop 13
    call parse('null',doc)
    call copy%validate(doc,result)
    if (result%valid() .or. index(result%message(),'invalid/const ') == 0) error stop 14
    call parse('{"properties":{"a":{"prefixItems":[true],"items":{"type":"integer"}}},'// &
                          '"required":["a"],"additionalProperties":false}',doc)
    call schema%compile(doc,error,source='container')
    if (allocated(error)) error stop 16
    doc = empty
    copy = schema
    call parse('false',doc)
    call schema%compile(doc,error,source='replacement')
    if (allocated(error)) error stop 17
    call parse('{"a":[null,false]}',doc)
    call copy%validate(doc,result)
    if (result%valid()) error stop 19
    if (index(result%message(),'container#/properties/a/items/type ') == 0) error stop 20
    if (index(result%message('data'),'data#/a/1'//new_line('a')) /= 1) error stop 21
    call parse('{"a":[null,1]}',doc)
    call copy%validate(doc,result)
    if (.not.result%valid() .or. result%failed() .or. len(result%message()) /= 0) error stop 23

    ! Copy a recursive graph and then fail to replace the original. Resolution
    ! failure must leave the original uncompiled and the copy independent.
    call parse('{"$ref":"#/$defs/list","$defs":{"list":{"type":"array","items":{"$ref":"#"}}}}',doc)
    call schema%compile(doc,error,source='list')
    if (allocated(error)) error stop 25
    copy = schema
    call parse('{"$ref":"#/missing"}',doc)
    call schema%compile(doc,error,source='broken')
    if (.not.allocated(error)) error stop 27
    if (index(error,'reference/unresolved broken#/$ref ') /= 1) error stop 28
    call schema%validate(doc,result)
    if (.not.result%failed() .or. index(result%message(),'runtime/uncompiled') == 0) error stop 29
    call parse('[[[]],[]]',doc)
    call copy%validate(doc,result)
    if (.not.result%valid()) error stop 31
    call parse('null',doc)
    call copy%validate(doc,result)
    if (result%valid()) error stop 32
    if (index(result%message(),'list#/$defs/list/type ') == 0) error stop 33
    ! Matching branches explain ambiguous oneOf failures. When none match,
    ! the caller needs the individual failures instead.
    call parse('{"oneOf":[{"type":"number"},{"type":"integer"},{"type":"null"}]}',doc)
    call schema%compile(doc,error,source='alternatives')
    if (allocated(error)) error stop 35
    doc = empty
    copy = schema
    call parse('2',doc)
    call copy%validate(doc,result)
    if (result%valid() .or. result%failed()) error stop 36
    msg = result%message()
    if (index(msg,'match/oneOf alternatives#/oneOf/0 ') == 0) error stop 37
    if (index(msg,'match/oneOf alternatives#/oneOf/1 ') == 0 .or. index(msg,'/oneOf/2') /= 0) error stop 38
    call parse('true',doc)
    call copy%validate(doc,result)
    if (result%valid() .or. result%failed()) error stop 39
    msg = result%message()
    if (index(msg,'/oneOf/0/type ') == 0 .or. index(msg,'/oneOf/1/type ') == 0) error stop 40
    if (index(msg,'/oneOf/2/type ') == 0) error stop 41
    saved = result
    call parse('null',doc)
    call copy%validate(doc,result)
    if (saved%message() /= msg .or. saved%failed()) error stop 45
    deallocate(msg)
    if (.not.result%valid() .or. result%failed() .or. len(result%message()) /= 0) error stop 42

    ! An anonymous DOM needs neither a source label nor a retrieval URI.
    call parse('true',doc)
    call schema%compile(doc,errmsg=error)
    if (allocated(error)) error stop 43
    call parse('null',doc)
    call schema%validate(doc,result)
    if (.not.result%valid()) error stop 44

    ! The failed predicate and its branch details must stay out of the report.
    call parse('{"if":{"anyOf":[false,false]},"then":true,"else":{"type":"string"}}',doc)
    call schema%compile(doc,error)
    if (allocated(error)) error stop 47
    copy = schema
    call parse('0',doc)
    call copy%validate(doc,result)
    if (result%valid() .or. result%failed()) error stop 48
    msg = result%message()
    if (index(msg,'#/else/type ') == 0 .or. index(msg,'#/if') /= 0) error stop 49
    deallocate(msg)
  end subroutine

  subroutine parse(text, document)
    character(*), intent(in) :: text
    type(json_document), intent(out) :: document
    character(:), allocatable :: errmsg

    call json_from_string(text, document, errmsg)
    if (allocated(errmsg)) error stop errmsg
  end subroutine

  subroutine uncompiled_pattern()
    use fjschema_pattern, only: compiled_pattern, pattern_ok, pattern_syntax_error
    type(compiled_pattern) :: pattern
    character(:), allocatable :: error
    integer :: stat

    if (pattern%matches('abc', error)) error stop 63
    if (.not.allocated(error)) error stop 64
    call pattern%compile('abc', stat, error)
    if (stat /= pattern_ok) error stop 65
    call pattern%compile('[', stat, error)
    if (stat /= pattern_syntax_error) error stop 66
    if (pattern%matches('abc', error)) error stop 67
    if (.not.allocated(error)) error stop 68
  end subroutine

  subroutine pattern_lifetime()
    type(schema_registry) :: registry
    type(compiled_schema) :: original, copy
    type(compiled_schema), allocatable :: sourced
    type(json_document) :: doc
    type(validation_result) :: result
    character(:), allocatable :: error

    call registry%register('rule', '{"pattern":"^a+$"}', error)
    if (allocated(error)) error stop error
    call registry%register('bad', '{"pattern":"["}', error)
    if (.not.allocated(error)) error stop 60
    call original%from_registry(registry, 'rule', error)
    if (allocated(error)) error stop error
    copy = original
    allocate(sourced, source=original)
    call parse('false', doc)
    call original%compile(doc, error)
    if (allocated(error)) error stop error
    call parse('"aaa"', doc)
    call copy%validate(doc, result)
    if (.not.result%valid()) error stop 61
    call parse('"aaab"', doc)
    call sourced%validate(doc, result)
    if (result%valid() .or. result%failed()) error stop 62
  end subroutine

  subroutine document_lifetime()
    type(json_document) :: original, duplicate, blank
    type(compiled_schema) :: rules
    type(schema_registry) :: registry
    type(validation_result) :: outcome
    character(:), allocatable :: errmsg
    character(*), parameter :: input = '{"a":[1,2.5,true,null,"text",[],{},{"b":false}]}'

    call parse('{"const":'//input//'}', original)
    duplicate = original
    call parse(input, original)
    call rules%compile(duplicate, errmsg)
    if (allocated(errmsg)) error stop 50

    duplicate = original
    original = blank
    duplicate = duplicate
    call rules%validate(duplicate, outcome)
    if (.not.outcome%valid()) error stop 51

    call parse('"another value"', original)
    duplicate = original
    call json_from_string('[1,', original, errmsg)
    if (.not.allocated(errmsg)) error stop 52
    call rules%validate(duplicate, outcome)
    if (outcome%valid() .or. outcome%failed()) error stop 53

    ! A failed read leaves an empty document, distinct from JSON null.
    call rules%validate(original, outcome)
    if (.not.outcome%failed()) error stop 54
    call rules%compile(original, errmsg)
    if (.not.allocated(errmsg)) error stop 55
    call registry%register('empty', original, errmsg)
    if (.not.allocated(errmsg)) error stop 56
  end subroutine

  subroutine long_array()
    type(json_document) :: original, duplicate
    integer, parameter :: n = 100000

    ! Copy and destroy a wide array without recursing down its list.
    call parse('['//repeat('0,',n-1)//'0]', original)
    duplicate = original
  end subroutine

end program
