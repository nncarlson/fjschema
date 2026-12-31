# SPDX-License-Identifier: MIT

cmake_minimum_required(VERSION 3.21)
file(STRINGS "${CMAKE_CURRENT_SOURCE_DIR}/VERSION" FJSCHEMA_VERSION LIMIT_COUNT 1)
project(fJSchema VERSION "${FJSCHEMA_VERSION}" LANGUAGES Fortran C)
set_property(DIRECTORY APPEND PROPERTY CMAKE_CONFIGURE_DEPENDS "${CMAKE_CURRENT_SOURCE_DIR}/VERSION")

# LFortran needs separate compilation to export INTENT(OUT) reset helpers
# from shared libraries.
add_compile_options(
  "$<$<COMPILE_LANG_AND_ID:Fortran,LFortran>:--std=f23;--no-implicit-typing;--no-implicit-arg-casting>"
  "$<$<COMPILE_LANG_AND_ID:Fortran,LFortran>:--separate-compilation>"
)
add_link_options("$<$<LINK_LANG_AND_ID:Fortran,LFortran>:--separate-compilation>")

if(PROJECT_IS_TOP_LEVEL)
  option(BUILD_SHARED_LIBS "Build shared libraries" ON)
  set(FJSCHEMA_BUILD_CLI ON)
  set(FJSCHEMA_BUILD_TESTING ON)
else()
  option(FJSCHEMA_BUILD_CLI "Build and install the fjschema command" OFF)
  option(FJSCHEMA_BUILD_TESTING "Build fJSchema tests" OFF)
endif()
option(FJSCHEMA_TEST_PARAMETER_LIST "Test the adapter with Parameter List" OFF)
if(FJSCHEMA_BUILD_TESTING AND FJSCHEMA_TEST_PARAMETER_LIST)
  # Parameter List supplies the same fYAJL target to both readers.
  if(NOT TARGET ParameterList::parameter_list)
    find_package(ParameterList CONFIG REQUIRED)
  endif()
endif()
include(cmake/FetchFYAJL.cmake)

include(cmake/fJSchemaPCRE2.cmake)

add_library(fjschema src/fjschema_pattern.F90 src/pattern.c src/fjschema_json.F90 src/schema_file.c src/fjschema_uri.F90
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

add_library(fJSchema::fjschema ALIAS fjschema)
# Parent-provided targets need not belong to an export set. The installed
# config resolves dependencies again in the consumer's environment.
target_link_libraries(fjschema PUBLIC "$<BUILD_INTERFACE:fYAJL::fyajl>"
  PRIVATE "$<BUILD_INTERFACE:${FJSCHEMA_PCRE2_TARGET}>")
set_target_properties(fjschema PROPERTIES
  Fortran_MODULE_DIRECTORY "${CMAKE_CURRENT_BINARY_DIR}/mod")
target_include_directories(fjschema PUBLIC "$<BUILD_INTERFACE:${CMAKE_CURRENT_BINARY_DIR}/mod>")
if(PROJECT_IS_TOP_LEVEL AND NOT BUILD_SHARED_LIBS AND NOT DEFINED CMAKE_POSITION_INDEPENDENT_CODE)
  set_property(TARGET fjschema PROPERTY POSITION_INDEPENDENT_CODE ON)
endif()

if(FJSCHEMA_BUILD_CLI OR FJSCHEMA_BUILD_TESTING)
  add_executable(fjschema_cli app/fjschema.F90)
  set_target_properties(fjschema_cli PROPERTIES OUTPUT_NAME fjschema)
  target_link_libraries(fjschema_cli PRIVATE fjschema)
endif()

include(adapters/parameter-list/ParameterListAdapter.cmake)
include(cmake/Install.cmake)

if(FJSCHEMA_BUILD_TESTING)
  enable_testing()
  find_package(Python3 REQUIRED COMPONENTS Interpreter)
  add_test(NAME fjschema.validation COMMAND ${Python3_EXECUTABLE} ${CMAKE_CURRENT_SOURCE_DIR}/test/check.py $<TARGET_FILE:fjschema_cli>)
  add_test(NAME fjschema.meta_schema COMMAND ${Python3_EXECUTABLE} ${CMAKE_CURRENT_SOURCE_DIR}/test/meta_schema.py $<TARGET_FILE:fjschema_cli>)
  add_test(NAME fjschema.mesh COMMAND ${Python3_EXECUTABLE} ${CMAKE_CURRENT_SOURCE_DIR}/test/mesh.py $<TARGET_FILE:fjschema_cli>)
  add_test(NAME fjschema.vof COMMAND ${Python3_EXECUTABLE} ${CMAKE_CURRENT_SOURCE_DIR}/test/vof.py $<TARGET_FILE:fjschema_cli>)
  add_test(NAME fjschema.sample_schemas COMMAND ${Python3_EXECUTABLE} ${CMAKE_CURRENT_SOURCE_DIR}/test/sample_schemas.py $<TARGET_FILE:fjschema_cli>)
  add_executable(vector_test test/fjschema_vector_adapter.F90)
  target_link_libraries(vector_test PRIVATE fjschema)
  add_test(NAME fjschema.vector COMMAND vector_test)
  add_executable(reader_test test/reader.F90)
  target_link_libraries(reader_test PRIVATE fjschema)
  add_test(NAME fjschema.reader COMMAND reader_test)
  add_executable(lifetime test/lifetime.F90)
  target_link_libraries(lifetime PRIVATE fjschema)
  add_test(NAME fjschema.lifetime COMMAND lifetime)
  add_executable(registry_test test/registry.F90)
  target_link_libraries(registry_test PRIVATE fjschema)
  add_test(NAME fjschema.registry COMMAND registry_test)
endif()

if(FJSCHEMA_BUILD_TESTING AND FJSCHEMA_TEST_PARAMETER_LIST)
  fjschema_add_parameter_list_adapter()
  add_executable(parameter_test test/parameters.F90)
  target_link_libraries(parameter_test PRIVATE fJSchema::parameter_list_adapter)
  add_test(NAME fjschema.parameters COMMAND parameter_test ${CMAKE_CURRENT_SOURCE_DIR}/test/schemas/mesh_2d.schema.json)
endif()

if(PROJECT_IS_TOP_LEVEL)
  add_subdirectory(example)

  add_executable(cycle_benchmark EXCLUDE_FROM_ALL test/cycle_benchmark.F90)
  target_link_libraries(cycle_benchmark PRIVATE fjschema)

  option(BUILD_HTML "Build HTML documentation and the man page (requires Sphinx)" OFF)
  if(BUILD_HTML)
    find_program(SPHINX_EXECUTABLE NAMES sphinx-build REQUIRED)
    add_subdirectory(doc/sphinx)
  endif()
endif()
