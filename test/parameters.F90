! SPDX-License-Identifier: MIT

! Apply the same compiled rules to both readers' representations.
program parameter_test

  use iso_fortran_env, only: int32, int64, real32, real64
  use ieee_arithmetic, only: ieee_value, ieee_quiet_nan, ieee_positive_inf
  use fjschema
  use parameter_list_schema_adapter, only: parameter_list_instance
  use parameter_list_type, only: parameter_list
  use parameter_list_json, only: parameters_from_json_string
  implicit none

  type :: custom
    integer :: id
  end type

  type(compiled_schema) :: schema
  character(:), allocatable :: error
  type(validation_result) :: result
  type(parameter_list) :: input, values
  class(parameter_list), pointer :: mesh, axis
  character(:), allocatable :: msg, filename
  integer :: n, stat

  call compile('{"type":"object","properties":{"a":{"type":"array","minItems":2,"maxItems":2,'// &
      '"items":{"type":"array","minItems":3,"maxItems":3,"items":{"type":"integer","minimum":1}}}},'// &
      '"required":["a"],"additionalProperties":false}')
  call both('{"a":[[1,2,3],[4,5,6]]}', .true.)
  call both('{"a":[[1,2,3],[4,5,0]]}', .false., '/a/1/2', '/properties/a/items/items/minimum')
  call both('{"a":[[1,2],[3,4]]}', .false., '/a/0', '/properties/a/items/minItems')
  call both('{"a":[[1,2,3]],"b":true}', .false., '/a', '/properties/a/minItems')
  call both('{}', .false., '', '/required')

  call compile('{"const":{"s":"é ","flags":[false,true],"a":[[1,2],[3,4]],"sub":{"x":2.5}}}')
  call both('{"a":[[1,2],[3,4]],"sub":{"x":2.5},"s":"é ","flags":[false,true]}', .true.)
  call both('{"a":[[1,3],[2,4]],"sub":{"x":2.5},"s":"é ","flags":[false,true]}', .false., '', '/const')
  call compile('{"properties":{"x":{"enum":[[0,1],[2,3]]},"v":{"prefixItems":[true,{"const":"ok"}]}}}')
  call both('{"x":[0.0,1.0],"v":["no","ok"]}', .true.)
  call both('{"x":[1,2]}', .false., '/x', '/properties/x/enum')
  call both('{"v":["no","no"]}', .false., '/v/1', '/properties/v/prefixItems/1/const')

  call compile('{"properties":{"a/b~":{"items":{"$ref":"#/$defs/positive"}}},'// &
      '"$defs":{"positive":{"allOf":[{"type":"number"},{"exclusiveMinimum":0}]}}}')
  call both('{"a/b~":[1.5,2.5]}', .true.)
  call both('{"a/b~":[1.5,-2.5]}', .false., '/a~1b~0/1', '/$defs/positive/allOf')

  call compile('{"if":{"required":["x"]},"then":{"properties":{"x":{"minimum":1}}},'// &
      '"else":{"required":["y"]}}')
  call both('{"x":2}', .true.)
  call both('{"x":0}', .false., '/x', '/then/properties/x/minimum')
  call both('{"y":3}', .true.)
  call both('{}', .false., '', '/else/required')

  ! Both dependencies inspect the containing sublist when "start" exists.
  call compile('{"properties":{"range":{"dependentRequired":{"start":["end"]},'// &
      '"dependentSchemas":{"start":{"properties":{"end":{"minimum":1}}}}}}}')
  call both('{"range":{"end":0}}', .true.)
  call both('{"range":{"start":0,"end":2}}', .true.)
  call both('{"range":{"start":0}}', .false., '/range', '/properties/range/dependentRequired/start')
  call both('{"range":{"start":0,"end":0}}', .false., '/range/end', &
      '/properties/range/dependentSchemas/start/properties/end/minimum')

  call compile('{"properties":{"a":{"contains":{"minimum":2},"minContains":1,"maxContains":1}}}')
  call both('{"a":[1,2,0]}', .true.)
  call both('{"a":[0,1]}', .false., '/a', '/properties/a/minContains')
  call both('{"a":[2,3]}', .false., '/a', '/properties/a/maxContains')
  call compile('{"properties":{"a":{"contains":{"contains":{"const":2}}}}}')
  call both('{"a":[[1,0],[2,3]]}', .true.)
  call both('{"a":[[1,0],[3,4]]}', .false., '/a', '/properties/a/contains')

  call compile('{"properties":{"a":{"uniqueItems":true}}}')
  call both('{"a":["aa","ab","ac"]}', .true.)
  call both('{"a":["aa","ab","aa"]}', .false., '/a', '/properties/a/uniqueItems')
  call both('{"a":[[1,2],[2,1]]}', .true.)
  call both('{"a":[[1,2],[2,1],[1,2]]}', .false., '/a', '/properties/a/uniqueItems')

  call compile('{"properties":{"a":{"items":{"multipleOf":3.0}}}}')
  call both('{"a":[-6,0,9]}', .true.)
  call both('{"a":[-3.0,1.5]}', .false., '/a/1', '/properties/a/items/multipleOf')

  call compile('{"properties":{"materials":{"propertyNames":{"not":{"const":"VOID"}},'// &
      '"additionalProperties":{"type":"number"}}}}')
  call both('{"materials":{"Cu":1}}', .true.)
  call both('{"materials":{"Cu":1,"VOID":2}}', .false., '/materials/VOID', '/properties/materials/propertyNames/not')
  call both('{"materials":{"Cu":false}}', .false., '/materials/Cu', '/properties/materials/additionalProperties/type')

  ! Each new child replaces the previous array view, including its rank.
  call compile('{"const":{"v":[1,2],"m":[[3,4],[5,6]],"w":["a","b"],"s":{"x":false}}}')
  call both('{"v":[1,2],"m":[[3,4],[5,6]],"w":["a","b"],"s":{"x":false}}', .true.)

  ! Programmatic parameters include kinds outside the JSON reader's defaults.
  call values%set('large', 9007199254740993_int64)
  call values%set('short', [1_int32, 2_int32])
  call values%set('single', [1.5_real32, 2.0_real32])
  call values%set('labels', [character(3) :: 'a', 'abc'])
  call compile('{"properties":{"large":{"const":9007199254740993},"short":{"const":[1,2]},'// &
      '"single":{"const":[1.5,2]},"labels":{"items":{"minLength":3},"const":["a  ","abc"]}}}')
  call schema%validate(parameter_list_instance(values), result)
  if (.not.result%valid()) error stop 1

  call values%set('table', reshape([character(2) :: 'a1', 'a2', 'b1', 'b2'], [2,2]))
  call compile('{"properties":{"table":{"const":[["a1","a2"],["b1","b2"]]}}}')
  call schema%validate(parameter_list_instance(values), result)
  if (.not.result%valid()) error stop 17

  call compile('{"anyOf":[true,{"not":false}]}')
  call values%set('bad', reshape([0.0_real64, ieee_value(0.0_real64, ieee_quiet_nan)], [1,2]))
  call schema%validate(parameter_list_instance(values), result)
  if (result%valid()) error stop 18
  call expect_nonfinite('#/bad/1/0')
  call values%set('bad', reshape([0.0_real64], [1,1]))
  axis => values%sublist('sub')
  call axis%set('ignored', (1.0, 1.0))
  call axis%set('z/~', ieee_value(0.0_real32, ieee_quiet_nan))
  call schema%validate(parameter_list_instance(values), result)
  if (result%valid()) error stop 20
  call expect_nonfinite('#/sub/z~1~0')

  call axis%set('z/~', 0.0_real32)
  call axis%set('v', [1.0_real32, ieee_value(0.0_real32, ieee_quiet_nan)])
  call schema%validate(parameter_list_instance(values), result)
  call expect_nonfinite('#/sub/v/1')

  block
    type(parameter_list) :: reals
    real(real64) :: inf
    inf = ieee_value(0.0_real64, ieee_positive_inf)
    call reals%set('scalar', inf)
    call schema%validate(parameter_list_instance(reals), result)
    call expect_nonfinite('#/scalar')
    call reals%set('scalar', 0.0_real64)
    call reals%set('vector', [inf])
    call schema%validate(parameter_list_instance(reals), result)
    call expect_nonfinite('#/vector/0')
    call reals%set('vector', [0.0_real64])
    call reals%set('matrix', reshape([0.0_real32, ieee_value(0.0_real32, ieee_quiet_nan)], [2,1]))
    call schema%validate(parameter_list_instance(reals), result)
    call expect_nonfinite('#/matrix/0/1')
  end block

  ! Unsupported members are absent even for name lookups and whole-object comparisons.
  block
    type(parameter_list) :: mixed

    call mixed%set('z', (1.0, 1.0))
    call mixed%set('custom', custom(1))
    call compile('{"const":{}}')
    call schema%validate(parameter_list_instance(mixed), result)
    if (.not.result%valid()) error stop 23

    call mixed%set('n', 3)
    call mixed%set('v', [(1.0, 1.0)])
    call mixed%set('empty', [complex ::])
    call mixed%set('m', reshape([custom(2)], [1,1]))
    axis => mixed%sublist('sub')
    call axis%set('hidden', custom(3))
    call mixed%set('tail', (2.0, 2.0))
    call compile('{"const":{"n":3,"sub":{}},"minProperties":2,"maxProperties":2,'// &
        '"required":["n","sub"],"propertyNames":{"enum":["n","sub"]},'// &
        '"properties":{"n":true,"sub":true},"additionalProperties":false}')
    call schema%validate(parameter_list_instance(mixed), result)
    if (.not.result%valid()) error stop 24
    call compile('{"required":["z"]}')
    call schema%validate(parameter_list_instance(mixed), result)
    if (result%valid() .or. result%failed() .or. index(result%message(),'/required') == 0) error stop 25
    call compile('{"properties":{"n":{"minimum":4}}}')
    call schema%validate(parameter_list_instance(mixed), result)
    if (index(result%message(),'instance#/n') /= 1) error stop 26
    if (.not.mixed%is_parameter('z')) error stop 27

    call axis%set('visible', [integer ::])
    call compile('{"const":{"n":3,"sub":{"visible":[]}}}')
    call schema%validate(parameter_list_instance(mixed), result)
    if (.not.result%valid()) error stop 28
  end block

  ! Optional properties can be hidden, but the original getter still sees them.
  block
    type(parameter_list) :: params
    integer :: steps

    call compile('{"properties":{"steps":{"type":"integer","minimum":1}},'// &
        '"dependentRequired":{"steps":["size"]},'// &
        '"dependentSchemas":{"steps":{"properties":{"size":{"minimum":1}}}}}')
    call params%set('steps', 2)
    call schema%validate(parameter_list_instance(params), result)
    if (index(result%message(),'/dependentRequired/steps') == 0) error stop 29
    call params%set('steps', (1.0, 2.0))
    call schema%validate(parameter_list_instance(params), result)
    if (.not.result%valid()) error stop 30
    call params%get('steps', steps, stat=stat, default=100)
    if (stat == 0) error stop 31
    call params%set('size', 0)
    call schema%validate(parameter_list_instance(params), result)
    if (.not.result%valid()) error stop 36
    call params%set('steps', 2)
    call schema%validate(parameter_list_instance(params), result)
    if (index(result%message(),'/dependentSchemas/steps/properties/size/minimum') == 0) error stop 37
    call params%set('size', 1)
    call schema%validate(parameter_list_instance(params), result)
    if (.not.result%valid()) error stop 32
    call compile('{"required":["steps"]}')
    call schema%validate(parameter_list_instance(params), result)
    if (.not.result%valid()) error stop 33
  end block

  block
    type(parameter_list) :: empty
    call empty%set('rows', reshape([real(real32) ::], [0,2]))
    call empty%set('columns', reshape([integer ::], [2,0]))
    call empty%set('hidden', reshape([complex ::], [0,2]))
    call compile('{"const":{"rows":[[],[]],"columns":[]}}')
    call schema%validate(parameter_list_instance(empty), result)
    if (.not.result%valid()) error stop 34
  end block

  call check_mapping(1_int32, '1')
  call check_mapping(2_int64, '2')
  call check_mapping(3.5_real32, '3.5')
  call check_mapping(4.5_real64, '4.5')
  call check_mapping(.true., 'true')
  call check_mapping('ab', '"ab"')
  call check_mapping((1.0, 2.0))
  call check_mapping(custom(1))

  ! A component validates only its own sublist. No default is inserted.
  call get_command_argument(1, length=n)
  allocate(character(n) :: filename)
  call get_command_argument(1, filename)
  call schema%load(filename, error)
  deallocate(filename)
  if (allocated(error)) error stop 2
  call parameters_from_json_string('{"other":0,"mesh":{"x-axis":{"coarse-grid":[0,1],"intervals":[4]},'// &
      '"y-axis":{"coarse-grid":[0,1],"intervals":[4]}}}', input, stat, msg)
  if (stat /= 0) error stop 3
  mesh => input%sublist('mesh')
  call schema%validate(parameter_list_instance(mesh), result)
  if (.not.result%valid()) error stop 4
  if (mesh%count() /= 2 .or. mesh%is_parameter('element-type')) error stop 5
  axis => mesh%sublist('y-axis')
  call axis%set('intervals', [0])
  call schema%validate(parameter_list_instance(mesh), result)
  if (result%valid()) error stop 6
  if (index(result%message(),'instance#/y-axis/intervals/0') == 0) error stop 7
  call axis%set('intervals', [2])
  call schema%validate(parameter_list_instance(mesh), result)
  if (.not.result%valid() .or. len(result%message()) /= 0) error stop 8

contains

  subroutine expect_nonfinite(path)
    character(*), intent(in) :: path

    if (.not.result%failed()) error stop 35
    if (index(result%message(),'runtime/instance ') /= 1) error stop result%message()
    if (index(result%message(),path) == 0) error stop result%message()
  end subroutine expect_nonfinite


  ! Each type must have the same visibility at all three ranks.
  subroutine check_mapping(value, json)
    class(*), intent(in) :: value
    character(*), optional, intent(in) :: json
    type(parameter_list) :: params
    class(*), allocatable :: v(:), m(:,:)

    allocate(v(1), m(1,1), source=value)
    call params%set('s', value)
    call params%set('v', v)
    call params%set('m', m)
    if (present(json)) then
      call compile('{"const":{"s":'//json//',"v":['//json//'],"m":[['//json//']]}}')
    else
      call compile('{"const":{}}')
    end if
    call schema%validate(parameter_list_instance(params), result)
    if (.not.result%valid()) error stop result%message()
  end subroutine check_mapping


  subroutine compile(text)
    character(*), intent(in) :: text
    type(json_document) :: doc

    call json_from_string(text, doc, msg)
    if (allocated(msg)) error stop 9
    call schema%compile(doc,error,source='component')
    if (allocated(error)) error stop 10
  end subroutine compile


  subroutine both(text, valid, path, rule)
    character(*), intent(in) :: text
    logical, intent(in) :: valid
    character(*), optional, intent(in) :: path, rule
    type(parameter_list) :: list
    type(json_document) :: doc
    type(validation_result) :: expected

    call json_from_string(text, doc, msg)
    if (allocated(msg)) error stop 11
    call parameters_from_json_string(text, list, stat, msg)
    if (stat /= 0) error stop 12
    call schema%validate(doc, expected)
    call schema%validate(parameter_list_instance(list), result)
    if ((expected%valid() .neqv. valid) .or. (result%valid() .neqv. valid)) then
      print *, text, expected%valid(), result%valid()
      print *, result%message()
      error stop 13
    end if
    if (valid) return
    if (result%message() /= expected%message()) error stop 14
    if (index(result%message(),'component#'//rule//' ') == 0) error stop 15
    if (index(result%message(),'instance#'//path//new_line('a')) /= 1) error stop 16
  end subroutine both

end program parameter_test
