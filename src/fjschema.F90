! SPDX-License-Identifier: MIT

! Public schema types and their shared, private graph representation.
! The compiler builds the graph. The evaluator reads it without retaining
! any instance data or changing the compiled rules.
module fjschema

  use fyajl_parser_type, only: JSON_ALLOW_COMMENTS => FYAJL_ALLOW_COMMENTS, &
      JSON_ALLOW_BANG_COMMENTS => FYAJL_ALLOW_BANG_COMMENTS, &
      JSON_ALLOW_TRAILING_COMMAS => FYAJL_ALLOW_TRAILING_COMMAS, &
      JSON_ALLOW_LEADING_DECIMAL_POINT => FYAJL_ALLOW_LEADING_DECIMAL_POINT
  use fjschema_pattern, only: compiled_pattern
  use fjschema_json, only: json_value
  use fjschema_instance, only: instance_view, number
  use fjschema_paths, only: member_name
  use fjschema_operands, only: integer_factors, operand
  implicit none
  private

  public :: json_document, json_from_file, json_from_string
  public :: JSON_ALLOW_COMMENTS, JSON_ALLOW_BANG_COMMENTS
  public :: JSON_ALLOW_TRAILING_COMMAS, JSON_ALLOW_LEADING_DECIMAL_POINT
  public :: schema_registry, compiled_schema, validation_result

  character(7), parameter :: names(*) = [character(7) :: 'array','boolean','integer','null','number','object','string']
  integer, parameter :: array_id=1, boolean_id=2, integer_id=3, null_id=4, number_id=5, object_id=6, string_id=7

  ! Keep the polymorphic root behind a pointer so that compiler-generated
  ! assignment temporaries never copy the internal DOM's owning pointers.
  type json_storage
    class(json_value), allocatable :: root
  end type

  type json_document
    private
    type(json_storage), pointer :: data => null()
  contains
    final :: release_document
    procedure, private :: assign_document
    generic :: assignment(=) => assign_document
  end type

  ! A VALIDATION_RESULT uses diagnostics for its primary error and supporting details.
  type diagnostic
    character(:), allocatable :: category          ! 'invalid', 'runtime' or 'match'
    character(:), allocatable :: code              ! schema keyword or runtime error code
    character(:), allocatable :: source            ! schema document label
    character(:), allocatable :: schema_pointer    ! JSON Pointer (RFC 6901) to the schema rule
    character(:), allocatable :: instance_pointer  ! JSON Pointer (RFC 6901) to the input value
    character(:), allocatable :: message           ! human-readable explanation
  end type

  ! The result of validating an instance against a compiled schema.
  ! If valid() is false, failed() distinguishes an evaluation failure
  ! from an invalid instance.
  type validation_result
    private
    logical :: is_valid = .false.
    type(diagnostic), allocatable :: error
    type(diagnostic), allocatable :: details(:)  ! composition branches in schema order
  contains
    procedure :: valid
    procedure :: failed
    procedure :: message
  end type

  ! A schema resource is a schema with its own identity (explicitly
  ! declared by "$id") and dialect. Without "$id", the root schema
  ! takes its identity from the document's base URI.
  type resource
    character(:), allocatable :: source, dialect
    character(:), allocatable :: uri        ! canonical base for relative references
    character(:), allocatable :: retrieval  ! original lookup URI, possibly different from $id
    integer :: root  ! index into graph%nodes for the resource's top-level schema
    integer :: document  ! index into graph%resources for the containing document root
  end type

  ! Validation rules
  !
  ! Compilation translates keywords into data for the evaluator. Assertions
  ! test the current instance directly. Applicators identify other schemas
  ! to evaluate and determine which instance values they apply to.

  ! Each numeric assertion has its own slot. Inclusive and exclusive
  ! bounds can both be present, and a bound of zero is significant.
  integer, parameter :: minimum=1, maximum=2, exclusive_minimum=3, exclusive_maximum=4
  character(16), parameter :: bound_names(*) = [character(16) :: 'minimum','maximum','exclusiveMinimum','exclusiveMaximum']

  type numeric_rules
    logical :: present(4) = .false.
    type(number) :: bound(4)
    type(integer_factors), allocatable :: divisor  ! positive integer from "multipleOf"
  end type

  ! Size assertions count Unicode code points, object members or array elements.
  ! Each limit is allocated only when its keyword is present.
  type size_rules
    type(number), allocatable :: lower, upper
  end type

  type string_rules
    type(size_rules) :: limits
    type(compiled_pattern), allocatable :: pattern
  end type

  ! Both "properties" and "dependentSchemas" map names(j) to children(j).
  ! The keyword determines whether the child sees a member or the whole object.
  type schema_map
    type(member_name), allocatable :: names(:)
    integer, allocatable :: children(:)  ! indices into graph%nodes
  end type

  ! Each entry of "dependentRequired" is a conditional list of names.
  ! Presence of the trigger alone activates it, regardless of its value.
  type required_dependency
    character(:), allocatable :: trigger
    type(member_name), allocatable :: required(:)
  end type

  type object_rules
    ! Assertions on the object. A required name need not occur in properties.
    type(size_rules) :: limits
    type(member_name), allocatable :: required(:)
    type(required_dependency), allocatable :: dependent_required(:)

    ! "propertyNames" applies a string schema to every member name,
    ! independently of the rules that apply to the corresponding value.
    integer :: property_names = 0  ! index into graph%nodes, 0 means keyword is absent

    ! Applicators on member values. additionalProperties applies to the
    ! members absent from the properties map.
    type(schema_map) :: properties
    integer :: additional = 0            ! index into graph%nodes, 0 means keyword is absent
  end type

  type array_rules
    ! Assertions on the array as a whole.
    logical :: unique_items = .false.
    type(size_rules) :: limits

    ! Applicators on elements. prefixItems maps JSON index j-1 to prefix(j).
    ! items applies after the prefix, or to every element if it is absent.
    integer, allocatable :: prefix(:)  ! indices into graph%nodes
    integer :: items = 0               ! index into graph%nodes, 0 means keyword is absent

    ! "contains" independently tests every element, including the prefix.
    ! Its limits count matches and apply only when "contains" is present.
    integer :: contains = 0  ! index into graph%nodes, 0 means keyword is absent
    type(size_rules) :: match_limits
  end type

  ! Composition applies several schemas to the same instance. A group
  ! selects how many branches must succeed. All three groups can coexist.
  integer, parameter :: all_of=1, any_of=2, one_of=3
  character(5), parameter :: group_names(*) = ['allOf','anyOf','oneOf']

  type branch_group
    integer, allocatable :: children(:)  ! indices into graph%nodes, in schema order
  end type

  type composition_rules
#ifdef FLANG_BUG20261222B
    ! Flang frees children only for the first element of a fixed-size array.
    type(branch_group), allocatable :: groups(:)
#else
    type(branch_group) :: groups(size(group_names))
#endif
    integer :: negated = 0  ! index into graph%nodes, 0 means "not" is absent
  end type

  ! "if" selects a branch on this same instance. Only keywords in the
  ! same schema object participate. Compile even an isolated "then" or
  ! "else" because a reference can target either subschema directly.
  type conditional_rules
    integer :: predicate = 0   ! index into graph%nodes, 0 means "if" is absent
    integer :: when_true = 0   ! index into graph%nodes, 0 means "then" is absent
    integer :: when_false = 0  ! index into graph%nodes, 0 means "else" is absent
  end type

  ! A $ref applies another schema to the same instance. Keep the original
  ! URI reference for diagnostics and link to the shared target after
  ! compiling every node. Other rules on the referring node still apply.
  type reference_rule
    character(:), allocatable :: text
    character(:), allocatable :: uri, fragment  ! resolved resource URI and decoded fragment
    integer :: target = 0  ! index into graph%nodes, 0 until resolved
  end type

  ! Each node represents one schema, whether the root or a subschema.
  ! A boolean schema stores its entire verdict in truth. An object schema
  ! leaves truth unallocated and combines all applicable rules below.
  type schema_node
    ! Identity and location
    integer :: resource_id              ! index into graph%resources
    character(:), allocatable :: pointer ! JSON Pointer in the source document

    character(:), allocatable :: anchor  ! optional name local to this resource

    ! Rules that apply to any instance value
    logical, allocatable :: truth
    logical, allocatable :: allowed(:)   ! "type" membership indexed by the type IDs

    ! Numeric assertions
    type(numeric_rules), allocatable :: numeric

    ! String assertions
    type(string_rules), allocatable :: string

    ! Equality assertions on arbitrary JSON values
    type(operand), allocatable :: constant, choices  ! "const" and "enum"

    ! Container rules apply only to instances of the corresponding type.
    ! A single schema can constrain both objects and arrays.
    type(object_rules), allocatable :: object
    type(array_rules), allocatable :: array

    ! Applicators on the current instance. Only dependentSchemas is
    ! restricted to objects. Its edges share the current cycle check.
    type(schema_map), allocatable :: dependent_schemas
    type(composition_rules), allocatable :: composition
    type(conditional_rules), allocatable :: conditional
    type(reference_rule), allocatable :: reference
  end type

  ! The graph owns the resources and nodes. Child indices remain stable
  ! when compilation grows the node array.
  type graph
    integer :: entry = 0  ! index into graph%nodes where validation starts
    integer :: scope = 0  ! current index into graph%resources during compilation
    integer :: used = 0
    type(resource), allocatable :: resources(:)
    type(schema_node), allocatable :: nodes(:)
  end type

  ! An offline collection of schema documents. Registration owns the
  ! translated nodes, so callers may release the input text or DOM.
  type schema_registry
    private
    type(graph), allocatable :: documents
  contains
    procedure, private :: register_text, register_document
    generic :: register => register_text, register_document
  end type

  ! Publish the graph only after successful compilation. Validation reads
  ! it without retaining any state from one instance to the next.
  type compiled_schema
    private
    type(graph), allocatable :: rules
  contains
    procedure :: from_registry
    procedure :: load
    procedure :: compile
    procedure, private :: validate_json, validate_view
    generic :: validate => validate_json, validate_view
  end type

  ! Registration translates each document into owned nodes. Linking is
  ! deferred so the documents can be registered in any order.
  interface
    module subroutine register_text(this, uri, text, errmsg)
      class(schema_registry), intent(inout) :: this
      character(*), intent(in) :: uri, text
      character(:), allocatable, intent(out) :: errmsg
    end subroutine register_text

    module subroutine register_document(this, uri, document, errmsg)
      class(schema_registry), intent(inout) :: this
      character(*), intent(in) :: uri
      type(json_document), intent(in) :: document
      character(:), allocatable, intent(out) :: errmsg
    end subroutine register_document
  end interface

  ! Compilation replaces the previous graph. load derives the retrieval
  ! URI from the filename. For a DOM, source labels diagnostics and
  ! base_uri supplies the retrieval URI. Only an explicit directory permits
  ! local file lookup. from_registry links the registered collection alone.
  interface
    module subroutine load(this, filename, errmsg, directory)
      class(compiled_schema), intent(out) :: this
      character(*), intent(in) :: filename
      character(:), allocatable, intent(out) :: errmsg
      character(*), optional, intent(in) :: directory
    end subroutine load

    module subroutine compile(this, document, errmsg, source, base_uri, directory)
      class(compiled_schema), intent(out) :: this
      type(json_document), intent(in) :: document
      character(:), allocatable, intent(out) :: errmsg
      character(*), optional, intent(in) :: source, base_uri, directory
    end subroutine compile

    module subroutine from_registry(this, registry, uri, errmsg)
      class(compiled_schema), intent(out) :: this
      type(schema_registry), intent(in) :: registry
      character(*), intent(in) :: uri
      character(:), allocatable, intent(out) :: errmsg
    end subroutine from_registry
  end interface

  ! Evaluation depends on the compiled graph and a borrowed instance view.
  ! Keep its traversal and branch state out of the compilation procedures.
  interface
    module subroutine validate_view(this, value, result)
      class(compiled_schema), intent(in) :: this
      class(instance_view), intent(in) :: value
      type(validation_result), intent(out) :: result
    end subroutine
  end interface

contains

  pure logical function valid(this)
    class(validation_result), intent(in) :: this

    valid = this%is_valid
  end function valid


  ! Runtime failures prevent an answer to the validation question.
  logical function failed(this)
    class(validation_result), intent(in) :: this

    failed = .false.
    if (allocated(this%error)) failed = this%error%category == 'runtime'
  end function failed


  ! Include both locations for assertion failures. A caller can supply
  ! a filename or another label for the instance being validated.
  function message(this, instance) result(text)
    class(validation_result), intent(in) :: this
    character(*), optional, intent(in) :: instance
    character(:), allocatable :: text, label
    integer :: i

    text = ''
    if (.not.allocated(this%error)) return
    label = 'instance'
    if (present(instance)) label = instance
    text = format_diagnostic(this%error)
    if (allocated(this%details)) then
      do i=1,size(this%details)
        text = text//new_line('a')//'  '//format_diagnostic(this%details(i))
      end do
    end if

  contains

    function format_diagnostic(d) result(line)
      type(diagnostic), intent(in) :: d
      character(:), allocatable :: line

      line = d%category//'/'//d%code//' '
      if (allocated(d%source)) line = line//d%source//'#'//d%schema_pointer//' '
      line = line//d%message
      if (allocated(d%instance_pointer)) line = label//'#'//d%instance_pointer//new_line('a')//line
    end function format_diagnostic

  end function message


  impure elemental subroutine release_document(this)
    type(json_document), intent(inout) :: this

    if (.not.associated(this%data)) return
    ! Explicitly release the dynamic type's components even on Flang (#237012).
    if (allocated(this%data%root)) deallocate(this%data%root)
    deallocate(this%data)
  end subroutine release_document


  impure elemental subroutine assign_document(lhs, rhs)
    use fjschema_json, only: clone_json
    class(json_document), intent(inout) :: lhs
    type(json_document), intent(in) :: rhs
    type(json_storage), pointer :: copy

    ! Finish reading the source before releasing it in a self-assignment.
    nullify(copy)
    if (associated(rhs%data)) then
      allocate(copy)
      call clone_json(rhs%data%root, copy%root)
    end if
    call release_document(lhs)
    lhs%data => copy
  end subroutine assign_document


  ! Only syntax extensions are selectable. Always read a complete document
  ! and validate UTF-8, regardless of other options supported by fYAJL.
  subroutine reader_options(options, flags, errmsg)
    integer, optional, intent(in) :: options
    integer, intent(out) :: flags
    character(:), allocatable, intent(out) :: errmsg
    integer, parameter :: supported = iany([JSON_ALLOW_COMMENTS, JSON_ALLOW_BANG_COMMENTS, &
        JSON_ALLOW_TRAILING_COMMAS, JSON_ALLOW_LEADING_DECIMAL_POINT])

    flags = 0
    if (present(options)) flags = options
    if (iand(flags, not(supported)) /= 0) errmsg = 'Unsupported JSON reader option bits'
  end subroutine reader_options


  subroutine json_from_file(filename, document, errmsg, options)
    use fjschema_json, only: read_file => json_from_file
    character(*), intent(in) :: filename
    type(json_document), intent(out) :: document
    character(:), allocatable, intent(out) :: errmsg
    integer, optional, intent(in) :: options
    integer :: flags

    call reader_options(options, flags, errmsg)
    if (allocated(errmsg)) return
    allocate(document%data)
    call read_file(filename, document%data%root, errmsg, flags)
    if (allocated(errmsg)) call release_document(document)
  end subroutine json_from_file


  subroutine json_from_string(text, document, errmsg, options)
    use fjschema_json, only: read_string => json_from_string
    character(*), intent(in) :: text
    type(json_document), intent(out) :: document
    character(:), allocatable, intent(out) :: errmsg
    integer, optional, intent(in) :: options
    integer :: flags, stat

    call reader_options(options, flags, errmsg)
    if (allocated(errmsg)) return
    allocate(document%data)
    call read_string(text, document%data%root, stat, errmsg, flags)
    if (stat /= 0) call release_document(document)
  end subroutine json_from_string


  subroutine validate_json(this, value, result)
    use fjschema_json_instance, only: dom_views
    class(compiled_schema), intent(in) :: this
    type(json_document), intent(in) :: value
    type(validation_result), intent(out) :: result
    type(dom_views), target :: root
    class(instance_view), pointer :: view

    if (.not.associated(value%data)) then
      result%error = diagnostic(category='runtime', code='instance', message='Empty JSON document')
      return
    end if
    view => root%get(value%data%root)
    if (associated(view)) then
      call validate_view(this, view, result)
    else
      result%error = diagnostic(category='runtime', code='instance', message='Invalid instance category')
    end if
  end subroutine validate_json

end module fjschema
