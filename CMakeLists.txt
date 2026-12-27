# SPDX-License-Identifier: MIT

cmake_minimum_required(VERSION 3.21)
file(STRINGS "${CMAKE_CURRENT_SOURCE_DIR}/VERSION" FJSCHEMA_VERSION LIMIT_COUNT 1)
project(fJSchema VERSION "${FJSCHEMA_VERSION}" LANGUAGES Fortran C)
set_property(DIRECTORY APPEND PROPERTY CMAKE_CONFIGURE_DEPENDS "${CMAKE_CURRENT_SOURCE_DIR}/VERSION")

include(CTest)
option(FJSCHEMA_TEST_PARAMETER_LIST "Test the adapter with an installed Parameter List" OFF)
if(BUILD_TESTING AND FJSCHEMA_TEST_PARAMETER_LIST)
  # The installed package supplies the same fYAJL target to both readers.
  find_package(ParameterList CONFIG REQUIRED)
endif()
include(cmake/FetchFYAJL.cmake)

if(NOT TARGET PCRE2::8BIT)
  find_package(PCRE2 10.33 CONFIG QUIET COMPONENTS 8BIT)
endif()
if(TARGET PCRE2::8BIT)
  set(FJSCHEMA_PCRE2_TARGET PCRE2::8BIT)
else()
  find_package(PkgConfig REQUIRED)
  pkg_check_modules(FJSCHEMA_PCRE2 REQUIRED IMPORTED_TARGET libpcre2-8>=10.33)
  set(FJSCHEMA_PCRE2_TARGET PkgConfig::FJSCHEMA_PCRE2)
endif()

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

target_link_libraries(fjschema PUBLIC fYAJL::fyajl PRIVATE ${FJSCHEMA_PCRE2_TARGET})
target_include_directories(fjschema PUBLIC ${CMAKE_CURRENT_BINARY_DIR})
add_executable(fjschema_cli app/fjschema.F90)
set_target_properties(fjschema_cli PROPERTIES OUTPUT_NAME fjschema)
target_link_libraries(fjschema_cli PRIVATE fjschema)
if(BUILD_TESTING)
  find_package(Python3 REQUIRED COMPONENTS Interpreter)
  add_test(NAME validation COMMAND ${Python3_EXECUTABLE} ${CMAKE_CURRENT_SOURCE_DIR}/test/check.py $<TARGET_FILE:fjschema_cli>)
  add_test(NAME meta_schema COMMAND ${Python3_EXECUTABLE} ${CMAKE_CURRENT_SOURCE_DIR}/test/meta_schema.py $<TARGET_FILE:fjschema_cli>)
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

if(BUILD_TESTING AND FJSCHEMA_TEST_PARAMETER_LIST)
  add_executable(parameter_test test/parameters.F90 adapters/parameter_list_schema_adapter.F90)
  target_link_libraries(parameter_test PRIVATE fjschema ParameterList::parameter_list)
  add_test(NAME parameters COMMAND parameter_test ${CMAKE_CURRENT_SOURCE_DIR}/sample-schemas/mesh_2d.schema.json)
endif()
