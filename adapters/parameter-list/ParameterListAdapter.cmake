# SPDX-License-Identifier: MIT

# Compile the adapter once in the consuming project, even for multiple users.
function(fjschema_add_parameter_list_adapter)
  if(TARGET fJSchema::parameter_list_adapter)
    return()
  endif()
  if(NOT TARGET ParameterList::parameter_list)
    find_package(ParameterList CONFIG REQUIRED)
  endif()

  add_library(fjschema_parameter_list_adapter STATIC
    "${CMAKE_CURRENT_FUNCTION_LIST_DIR}/src/parameter_list_schema_adapter.F90")
  add_library(fJSchema::parameter_list_adapter ALIAS fjschema_parameter_list_adapter)
  set(mod_dir "${CMAKE_CURRENT_BINARY_DIR}/fjschema-parameter-list-mod")
  set_target_properties(fjschema_parameter_list_adapter PROPERTIES
    Fortran_MODULE_DIRECTORY "${mod_dir}"
    POSITION_INDEPENDENT_CODE ON)
  target_include_directories(fjschema_parameter_list_adapter PUBLIC "${mod_dir}")
  target_link_libraries(fjschema_parameter_list_adapter PUBLIC
    fJSchema::fjschema ParameterList::parameter_list)
endfunction()
