! SPDX-License-Identifier: MIT

module fjschema_pattern
  use iso_c_binding, only: c_char, c_int, c_int8_t, c_size_t, c_ptr, c_f_pointer, c_null_char
  implicit none
  private
  ! Compilation statuses shared with pattern.c.
  integer, parameter, public :: pattern_ok = 0, pattern_syntax_error = 1, &
      pattern_limit_exceeded = 2, pattern_engine_error = 3

  ! Only this module supplies the trusted, process-local PCRE2 byte stream.
  type, public :: compiled_pattern
    private
    integer(c_int8_t), allocatable :: bytes(:)
  contains
    procedure :: compile
    procedure :: matches
  end type

  interface
    integer(c_int) function encode(text, n, bytes, size, msg, cap) bind(c,name='fjschema_pattern_compile')
      import
      character(kind=c_char), intent(in) :: text(*)
      integer(c_size_t), value :: n, cap
      type(c_ptr), intent(out) :: bytes
      integer(c_size_t), intent(out) :: size
      character(kind=c_char), intent(out) :: msg(*)
    end function

    subroutine release(bytes) bind(c,name='fjschema_pattern_free')
      import
      type(c_ptr), value :: bytes
    end subroutine

    integer(c_int) function search(bytes, text, n, msg, cap) bind(c,name='fjschema_pattern_search')
      import
      integer(c_int8_t), intent(in) :: bytes(*)
      character(kind=c_char), intent(in) :: text(*)
      integer(c_size_t), value :: n, cap
      character(kind=c_char), intent(out) :: msg(*)
    end function
  end interface

contains

  subroutine compile(this, text, stat, errmsg)
    class(compiled_pattern), intent(out) :: this
    character(*), intent(in) :: text
    integer, intent(out) :: stat
    character(:), allocatable, intent(out) :: errmsg
    character(320) :: msg
    type(c_ptr) :: bytes
    integer(c_size_t) :: n
    integer(c_int8_t), pointer :: raw(:)

    stat = encode(text, len(text,kind=c_size_t), bytes, n, msg, len(msg,kind=c_size_t))
    if (stat /= pattern_ok) then
      errmsg = msg(:index(msg,c_null_char)-1)
      return
    end if
    call c_f_pointer(bytes, raw, [n])
    this%bytes = raw
    call release(bytes)
  end subroutine compile

  logical function matches(this, text, errmsg)
    class(compiled_pattern), intent(in) :: this
    character(*), intent(in) :: text
    character(:), allocatable, intent(out) :: errmsg
    character(320) :: msg
    integer(c_int) :: stat

    if (.not.allocated(this%bytes)) then
      matches = .false.
      errmsg = 'Pattern has not been compiled'
      return
    end if
    stat = search(this%bytes, text, len(text,kind=c_size_t), msg, len(msg,kind=c_size_t))
    matches = stat == 1
    if (stat < 0) errmsg = msg(:index(msg,c_null_char)-1)
  end function matches

end module fjschema_pattern
