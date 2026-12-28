! SPDX-License-Identifier: MIT

! Optional adapter for validating a component's parameter list in place.
module parameter_list_schema_adapter

  use iso_fortran_env, only: int32, int64, real32, real64
  use ieee_arithmetic, only: ieee_is_finite
  use fjschema_instance
  use fjschema_paths, only: token, index_token
  use parameter_list_type, only: parameter_list, parameter_list_iterator
  implicit none
  private

  public :: parameter_list_instance

  integer, parameter :: list_object=1, vector=2, matrix=3


  interface supported
    module procedure supported_scalar, supported_vector, supported_matrix
  end interface

  ! A parameter list presents an object. Each traversal copies its
  ! initial iterator, sharing the list storage with the caller.
  type, extends(object_view) :: list_view
    type(parameter_list_iterator) :: first
  contains
    procedure :: begin => begin_list
    procedure :: check => check_view
  end type

  ! A matrix is an array of columns. Only one pointer is associated.
  type, extends(array_view) :: parameter_array
    class(*), pointer :: values(:) => null(), columns(:,:) => null()
  contains
    procedure :: begin => begin_array
  end type

  ! The iterator's position is independent of the child views it lends.
  ! The next child can have a different type without requiring allocation.
  type, extends(child_iterator) :: parameter_iterator
    integer :: source
    type(parameter_list_iterator) :: list
    type(parameter_array) :: data
    integer(int64) :: position = 1
    type(list_view) :: object
    type(parameter_array) :: array
    type(boolean_view) :: boolean
    type(number_view) :: numeric
    type(string_view) :: string
  contains
    procedure :: at_end
    procedure :: next
    procedure :: name
    procedure :: value => child_value
  end type

contains

  subroutine begin_list(this, it)
    class(list_view), intent(in) :: this
    class(child_iterator), allocatable, intent(out) :: it

    allocate(parameter_iterator :: it)
    select type (it)
    type is (parameter_iterator)
      call start_list(this, it)
    end select
  end subroutine begin_list


  subroutine begin_array(this, it)
    class(parameter_array), intent(in) :: this
    class(child_iterator), allocatable, intent(out) :: it

    allocate(parameter_iterator :: it)
    select type (it)
    type is (parameter_iterator)
      it%source = merge(matrix, vector, associated(this%columns))
      it%data = this
    end select
  end subroutine begin_array


  subroutine check_view(this, errmsg)
    class(list_view), intent(in) :: this
    character(:), allocatable, intent(out) :: errmsg
    character(:), allocatable :: path

    call check_parameters(this, path)
    if (allocated(path)) errmsg = 'Nonfinite number at #'//path
  end subroutine check_view


  logical function at_end(this)
    class(parameter_iterator), intent(in) :: this

    select case (this%source)
    case (list_object)
      at_end = this%list%at_end()
    case (vector)
      at_end = this%position > size(this%data%values, kind=int64)
    case (matrix)
      at_end = this%position > size(this%data%columns, 2, kind=int64)
    case default
      at_end = .true.
    end select
  end function at_end


  subroutine next(this)
    class(parameter_iterator), intent(inout) :: this

    select case (this%source)
    case (list_object)
      call this%list%next
      call skip_unsupported(this%list)
    case (vector, matrix)
      this%position = this%position + 1
    end select
  end subroutine next


  function name(this) result(key)
    class(parameter_iterator), intent(in) :: this
    character(:), allocatable :: key

    key = this%list%name()
  end function name


  subroutine start_list(value, it)
    class(list_view), intent(in) :: value
    type(parameter_iterator), intent(out) :: it

    it%source = list_object
    it%list = value%first
    call skip_unsupported(it%list)
  end subroutine start_list


  ! Filter before exposing the name, even for lookups that never call value().
  subroutine skip_unsupported(list)
    type(parameter_list_iterator), intent(inout) :: list

    do while (.not.list%at_end())
      if (list%is_sublist()) return
      if (list%is_scalar()) then
        if (supported(list%scalar())) return
      else if (list%is_vector()) then
        if (supported(list%vector())) return
      else if (list%is_matrix()) then
        if (supported(list%matrix())) return
      end if
      call list%next
    end do
  end subroutine skip_unsupported


  ! Apply the same type mapping at each rank, including zero-sized arrays.
  ! Finiteness is a separate check on values of supported real types.
  logical function supported_scalar(value)
    class(*), intent(in) :: value

    supported_scalar = .true.
    select type (value)
    type is (integer(int32))
    type is (integer(int64))
    type is (real(real32))
    type is (real(real64))
    type is (logical)
    type is (character(*))
    class default
      supported_scalar = .false.
    end select
  end function supported_scalar


  logical function supported_vector(value)
    class(*), intent(in) :: value(:)

    supported_vector = .true.
    select type (value)
    type is (integer(int32))
    type is (integer(int64))
    type is (real(real32))
    type is (real(real64))
    type is (logical)
    type is (character(*))
    class default
      supported_vector = .false.
    end select
  end function supported_vector


  logical function supported_matrix(value)
    class(*), intent(in) :: value(:,:)

    supported_matrix = .true.
    select type (value)
    type is (integer(int32))
    type is (integer(int64))
    type is (real(real32))
    type is (real(real64))
    type is (logical)
    type is (character(*))
    class default
      supported_matrix = .false.
    end select
  end function supported_matrix


  function child_value(this) result(view)
    class(parameter_iterator), target, intent(inout) :: this
    class(instance_view), pointer :: view

    type(parameter_list), pointer :: sublist
    class(*), pointer :: scalar
    class(*), pointer :: v(:)
    class(*), pointer :: a2(:,:)

    select case (this%source)
    case (list_object)
      if (this%list%is_sublist()) then
        sublist => this%list%sublist()
        this%object = parameter_list_instance(sublist)
        view => this%object
      else if (this%list%is_scalar()) then
        scalar => this%list%scalar()
        view => scalar_view(this, scalar)
      else if (this%list%is_vector()) then
        v => this%list%vector()
        this%array%values => v
        nullify(this%array%columns)
        view => this%array
      else if (this%list%is_matrix()) then
        a2 => this%list%matrix()
        this%array%columns => a2
        nullify(this%array%values)
        view => this%array
      else
        error stop 'ParameterList adapter: unexpected member rank'
      end if
    case (matrix)
      ! Parameter List stores successive inner JSON arrays in successive columns.
      select type (a => this%data%columns)
      type is (character(*))
        this%array%values => a(:,this%position)
      class default
        this%array%values => a(:,this%position)
      end select
      view => this%array
    case (vector)
      ! Select character type before indexing. GNU Fortran can use a
      ! one-byte stride for elements of an unlimited polymorphic array.
      select type (a => this%data%values)
      type is (character(*))
        this%string%value => a(this%position)
        view => this%string
      class default
        view => scalar_view(this, a(this%position))
      end select
    case default
      error stop 'ParameterList adapter: unknown iterator source'
    end select
  end function child_value


  ! Inspect real storage directly before evaluation. Build a JSON Pointer
  ! only on failure, relative to the supplied list.
  recursive subroutine check_parameters(value, path)
    type(list_view), intent(in) :: value
    character(:), allocatable, intent(out) :: path
    type(parameter_iterator) :: it
    integer(int64) :: i, ij(2)
    class(*), pointer :: scalar, v(:), a2(:,:)

    call start_list(value, it)
    do while (.not.it%at_end())
      if (it%list%is_sublist()) then
        call check_parameters(parameter_list_instance(it%list%sublist()), path)
      else if (it%list%is_scalar()) then
        scalar => it%list%scalar()
        select type (a => scalar)
        type is (real(real32))
          if (.not.ieee_is_finite(a)) path = ''
        type is (real(real64))
          if (.not.ieee_is_finite(a)) path = ''
        end select
      else if (it%list%is_vector()) then
        v => it%list%vector()
        select type (a => v)
        type is (real(real32))
          if (.not.all(ieee_is_finite(a))) then
            i = findloc(ieee_is_finite(a), .false., dim=1, kind=int64)
            path = index_token(i-1)
          end if
        type is (real(real64))
          if (.not.all(ieee_is_finite(a))) then
            i = findloc(ieee_is_finite(a), .false., dim=1, kind=int64)
            path = index_token(i-1)
          end if
        end select
      else if (it%list%is_matrix()) then
        ! Each column is an inner JSON array.
        a2 => it%list%matrix()
        select type (a => a2)
        type is (real(real32))
          if (.not.all(ieee_is_finite(a))) then
            ij = findloc(ieee_is_finite(a), .false., kind=int64)
            path = index_token(ij(2)-1)//index_token(ij(1)-1)
          end if
        type is (real(real64))
          if (.not.all(ieee_is_finite(a))) then
            ij = findloc(ieee_is_finite(a), .false., kind=int64)
            path = index_token(ij(2)-1)//index_token(ij(1)-1)
          end if
        end select
      end if
      if (allocated(path)) then
        path = token(it%name())//path
        return
      end if
      call it%next
    end do
  end subroutine check_parameters


  function parameter_list_instance(list) result(view)
    class(parameter_list), intent(in) :: list
    type(list_view) :: view

    view%first = parameter_list_iterator(list)
  end function parameter_list_instance


  function scalar_view(this, value) result(view)
    class(parameter_iterator), target, intent(inout) :: this
    class(*), target, intent(in) :: value
    class(instance_view), pointer :: view

    select type (value)
    type is (integer(int32))
      view => this%numeric
      this%numeric%value = number(integral_storage=.true., i=int(value,int64))
    type is (integer(int64))
      view => this%numeric
      this%numeric%value = number(integral_storage=.true., i=value)
    type is (real(real32))
      view => this%numeric
      this%numeric%value = number(r=real(value,real64))
    type is (real(real64))
      view => this%numeric
      this%numeric%value = number(r=value)
    type is (logical)
      view => this%boolean
      this%boolean%value = value
    type is (character(*))
      view => this%string
      this%string%value => value
    class default
      error stop 'ParameterList adapter: unexpected scalar type after filtering'
    end select
  end function scalar_view
end module parameter_list_schema_adapter
