# SPDX-License-Identifier: MIT

cmake_minimum_required(VERSION 3.21)
project(AdapterConsumer LANGUAGES Fortran)
enable_testing()

if(EMBED_FJSCHEMA)
  add_subdirectory(../.. fjschema)
else()
  find_package(fJSchema CONFIG REQUIRED)
endif()

# Both executables share the adapter module in a parallel build.
foreach(app IN ITEMS first second)
  fjschema_add_parameter_list_adapter()
  add_executable(${app} app/main.F90)
  target_link_libraries(${app} PRIVATE fJSchema::parameter_list_adapter)
  add_test(NAME ${app} COMMAND ${app})
endforeach()
