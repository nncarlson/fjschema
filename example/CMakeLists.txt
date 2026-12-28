# SPDX-License-Identifier: MIT

foreach(example IN ITEMS validate_file validate_string schema_registry)
  add_executable(${example} ${example}.F90)
  target_link_libraries(${example} PRIVATE fJSchema::fjschema)
  add_test(NAME fjschema.example.${example} COMMAND ${example}
           WORKING_DIRECTORY "${PROJECT_SOURCE_DIR}")
endforeach()
