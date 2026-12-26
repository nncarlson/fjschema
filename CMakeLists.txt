cmake_minimum_required(VERSION 3.18)
project(fJSchema LANGUAGES Fortran C)
add_library(fjschema vendor/fyajl_parser_type.F90 src/fjschema_json.F90 src/schema_file.c src/fjschema_uri.F90
  src/fjschema_paths.F90 src/fjschema_instance.F90 src/fjschema_json_instance.F90 src/fjschema_operands.F90 src/fjschema.F90
  src/fjschema-compile_impl.F90 src/fjschema-compile_node_impl.F90 src/fjschema-validate_view_impl.F90)

# Compiler bug workarounds
set_source_files_properties(src/fjschema.F90 src/fjschema-compile_node_impl.F90
  src/fjschema-validate_view_impl.F90 PROPERTIES Fortran_PREPROCESS ON)
if(CMAKE_Fortran_COMPILER_ID STREQUAL "IntelLLVM")
  target_compile_definitions(fjschema PRIVATE INTEL_BUG20261219)
elseif(CMAKE_Fortran_COMPILER_ID STREQUAL "LLVMFlang")
  target_compile_definitions(fjschema PRIVATE FLANG_ISSUE237012)
  # LLVM PR 224345 is on main but absent from the 23.1.7 runtime.
  if(CMAKE_Fortran_COMPILER_VERSION VERSION_LESS 24)
    target_compile_definitions(fjschema PRIVATE FLANG_BUG20261222B)
  endif()
endif()

set(PETACA_SOURCE_DIR "" CACHE PATH "Optional Petaca checkout for parameter_list validation")
if(PETACA_SOURCE_DIR)
  # Use only the parameter list type. Petaca also ships copies of json and fYAJL.
  add_library(petaca_schema_adapter adapters/petaca_schema_adapter.f90
    ${PETACA_SOURCE_DIR}/src/parameter_list_type.F90)
  target_link_libraries(petaca_schema_adapter PUBLIC fjschema)
  target_compile_definitions(petaca_schema_adapter PRIVATE
    $<$<COMPILE_LANG_AND_ID:Fortran,GNU>:GNU_PR93762;GNU_PR114827>
    $<$<COMPILE_LANG_AND_ID:Fortran,NAG>:NAG_BUG20231204;NAG_BUG20231206>
    $<$<COMPILE_LANG_AND_ID:Fortran,Intel,IntelLLVM>:INTEL_BUG20231205>)
endif()
target_include_directories(fjschema PUBLIC ${CMAKE_CURRENT_BINARY_DIR})
add_executable(fjschema_cli app/fjschema.F90)
set_target_properties(fjschema_cli PROPERTIES OUTPUT_NAME fjschema)
target_link_libraries(fjschema_cli PRIVATE fjschema)
include(CTest)
if(BUILD_TESTING)
  find_package(Python3 REQUIRED COMPONENTS Interpreter)
  add_test(NAME validation COMMAND ${Python3_EXECUTABLE} ${CMAKE_CURRENT_SOURCE_DIR}/test/check.py $<TARGET_FILE:fjschema_cli>)
  add_test(NAME mesh COMMAND ${Python3_EXECUTABLE} ${CMAKE_CURRENT_SOURCE_DIR}/test/mesh.py $<TARGET_FILE:fjschema_cli>)
  add_test(NAME vof COMMAND ${Python3_EXECUTABLE} ${CMAKE_CURRENT_SOURCE_DIR}/test/vof.py $<TARGET_FILE:fjschema_cli>)
  add_test(NAME sample_schemas COMMAND ${Python3_EXECUTABLE} ${CMAKE_CURRENT_SOURCE_DIR}/test/sample_schemas.py $<TARGET_FILE:fjschema_cli>)
  add_executable(vector_test test/fjschema_vector_adapter.F90)
  target_link_libraries(vector_test PRIVATE fjschema)
  add_test(NAME vector COMMAND vector_test)
  add_executable(cycle_benchmark EXCLUDE_FROM_ALL test/cycle_benchmark.F90)
  target_link_libraries(cycle_benchmark PRIVATE fjschema)
  add_executable(lifetime test/lifetime.F90)
  target_link_libraries(lifetime PRIVATE fjschema)
  add_test(NAME lifetime COMMAND lifetime)
  add_executable(registry_test test/registry.F90)
  target_link_libraries(registry_test PRIVATE fjschema)
  add_test(NAME registry COMMAND registry_test)
endif()

if(BUILD_TESTING AND PETACA_SOURCE_DIR)
  add_executable(parameter_test test/parameters.f90
    ${PETACA_SOURCE_DIR}/src/parameter_list_json.F90
    ${PETACA_SOURCE_DIR}/src/f90_assert.F90)
  target_include_directories(parameter_test PRIVATE ${PETACA_SOURCE_DIR}/include)
  target_link_libraries(parameter_test PRIVATE petaca_schema_adapter)
  add_test(NAME parameters COMMAND parameter_test ${CMAKE_CURRENT_SOURCE_DIR}/sample-schemas/mesh_2d.schema.json)
endif()
