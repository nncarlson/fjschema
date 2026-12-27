! SPDX-License-Identifier: MIT

! This adapter presents a rank-one real64 array as a JSON array of numbers.
! For example, the vector [10, 20, 30] has three children at JSON
! Pointer locations /0, /1 and /2. There are no nested containers.
!
! The adapter uses only the public fjschema_instance interface. The root
! vector_view borrows the array, and each iterator reuses one number_view
! to present successive elements to the evaluator.
module fjschema_vector_adapter

  use iso_fortran_env, only: real64
  use ieee_arithmetic, only: ieee_is_finite
  use fjschema_instance
  implicit none
  private
  public :: vector_instance

  type, extends(array_view) :: vector_view
    real(real64), pointer :: data(:) => null()
  contains
    procedure :: check
    procedure :: begin
  end type

  type, extends(child_iterator) :: vector_iterator
    real(real64), pointer :: data(:)
    integer :: position = 1
    type(number_view) :: current
  contains
    procedure :: at_end
    procedure :: next
    procedure :: name
    procedure :: value
  end type

contains

  function vector_instance(data) result(view)
    real(real64), target, intent(in) :: data(:)
    type(vector_view) :: view

    view%data => data
  end function

  ! Check every element, including those the schema leaves unconstrained.
  subroutine check(this, errmsg)
    class(vector_view), intent(in) :: this
    character(:), allocatable, intent(out) :: errmsg
    character(32) :: position
    integer :: i

    do i=1,size(this%data)
      if (ieee_is_finite(this%data(i))) cycle
      write(position,'(i0)') i-1
      errmsg = 'Nonfinite numeric value at #/'//trim(position)
      return
    end do
  end subroutine

  subroutine begin(this, it)
    class(vector_view), intent(in) :: this
    class(child_iterator), allocatable, intent(out) :: it

    allocate(vector_iterator :: it)
    select type (it)
    type is (vector_iterator)
      it%data => this%data
    end select
  end subroutine

  logical function at_end(this)
    class(vector_iterator), intent(in) :: this
    at_end = this%position > size(this%data)
  end function

  subroutine next(this)
    class(vector_iterator), intent(inout) :: this
    this%position = this%position + 1
  end subroutine

  function name(this) result(key)
    class(vector_iterator), intent(in) :: this
    character(:), allocatable :: key
    if (this%at_end()) error stop 'Iterator exhausted'
    key = ''  ! Array elements have no name.
  end function

  function value(this) result(view)
    class(vector_iterator), target, intent(inout) :: this
    class(instance_view), pointer :: view

    this%current%value = number(r=this%data(this%position))
    view => this%current
  end function

end module fjschema_vector_adapter


program test_vector_adapter
  use iso_fortran_env, only: int64, real64
  use ieee_arithmetic, only: ieee_value, ieee_quiet_nan, ieee_positive_inf, ieee_negative_inf
  use fjschema
  use fjschema_vector_adapter
  use fjschema_instance, only: string_view, null_view, boolean_view, number_view, number
  implicit none
  type(compiled_schema) :: schema
  type(schema_registry) :: registry
  character(:), allocatable :: error
  type(validation_result) :: result
  type(string_view) :: text
  character(2), target :: label = 'a '
  real(real64), target :: data(3) = [1,2,3]

  call registry%register('vector.json', &
      '{"allOf":[{"items":{"minimum":0}},{"const":[1,2,3]}]}', error)
  if (allocated(error)) error stop 1
  call schema%from_registry(registry, 'vector.json', error)
  if (allocated(error)) error stop 2

  call schema%validate(vector_instance(data), result)
  if (.not.result%valid()) error stop 3
  data(2) = -1
  call schema%validate(vector_instance(data), result)
  if (result%valid()) error stop 4
  if (result%failed() .or. index(result%message(),'instance#/1') == 0) error stop 5
  call registry%register('unique.json','{"uniqueItems":true}',error)
  if (allocated(error)) error stop 6
  call schema%from_registry(registry,'unique.json',error)
  if (allocated(error)) error stop 7
  call schema%validate(vector_instance(data),result)
  if (.not.result%valid()) error stop 8
  data(3) = data(2)
  call schema%validate(vector_instance(data),result)
  if (result%valid() .or. result%failed()) error stop 9
  if (index(result%message(),'indices 1 and 2') == 0) error stop 10

  ! Scalars can be supplied directly without implementing an iterator.
  call registry%register('scalar.json','{"enum":[null,true,2,"a "]}',error)
  if (allocated(error)) error stop 11
  call schema%from_registry(registry,'scalar.json',error)
  if (allocated(error)) error stop 12
  call schema%validate(null_view(),result)
  if (.not.result%valid()) error stop 13
  call schema%validate(boolean_view(value=.true.),result)
  if (.not.result%valid()) error stop 14
  call schema%validate(number_view(value=number(r=2.0d0)),result)
  if (.not.result%valid()) error stop 15
  call schema%validate(number_view(value=number(integral_storage=.true., i=2_int64)),result)
  if (.not.result%valid()) error stop 'Integer rejected'
  call schema%validate(text,result)
  if (.not.result%failed()) error stop 16
  text%value => label
  call schema%validate(text,result)
  if (.not.result%valid()) error stop 17
  label = 'ab'
  call schema%validate(text,result)
  if (result%valid() .or. result%failed()) error stop 18

  call check_nonfinite('true')
  call check_nonfinite('{"const":1.5}')
  call check_nonfinite('{"not":{"type":"number"}}')
  call check_nonfinite('{"anyOf":[true,{"minimum":0}]}')

contains

  subroutine check_nonfinite(rule)
    character(*), intent(in) :: rule
    type(schema_registry) :: rules
    real(real64) :: bad(3)
    integer :: i

    call rules%register('rule',rule,error)
    if (allocated(error)) error stop error
    call schema%from_registry(rules,'rule',error)
    if (allocated(error)) error stop error

    bad = [ieee_value(0.0_real64,ieee_quiet_nan), ieee_value(0.0_real64,ieee_positive_inf), &
           ieee_value(0.0_real64,ieee_negative_inf)]
    do i=1,size(bad)
      call schema%validate(number_view(value=number(r=bad(i))),result)
      call expect_instance_error()
      data(2) = bad(i)
      call schema%validate(vector_instance(data),result)
      call expect_instance_error()
      if (index(result%message(),'#/1') == 0) error stop 'Missing vector index'
    end do
  end subroutine

  subroutine expect_instance_error()
    if (result%valid() .or. .not.result%failed()) error stop 'Expected a runtime failure'
    if (index(result%message(),'runtime/instance ') /= 1) error stop result%message()
  end subroutine
end program
