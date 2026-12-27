# SPDX-License-Identifier: MIT

cmake_minimum_required(VERSION 3.21)
project(Consumer LANGUAGES Fortran)
enable_testing()

if(EMBED_FJSCHEMA)
  add_subdirectory(../.. fjschema)
  if(NOT FJSCHEMA_BUILD_TESTING AND NOT FJSCHEMA_BUILD_CLI AND TARGET fjschema_cli)
    message(FATAL_ERROR "Embedded build unexpectedly added the CLI")
  endif()
else()
  find_package(fJSchema 0.9 CONFIG REQUIRED)
endif()

add_executable(consumer ../fpm-consumer/app/main.F90)
target_link_libraries(consumer PRIVATE fJSchema::fjschema)
add_test(NAME consumer COMMAND consumer)
