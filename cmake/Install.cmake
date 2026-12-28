# SPDX-License-Identifier: MIT

include(CMakePackageConfigHelpers)

set_target_properties(fjschema PROPERTIES
  VERSION "${PROJECT_VERSION}"
  SOVERSION "${PROJECT_VERSION_MAJOR}")

# Keep the executable and co-installed shared libraries relocatable.
if(APPLE)
  set(loader_path "@loader_path")
elseif(UNIX)
  set(loader_path "$ORIGIN")
endif()
if(BUILD_SHARED_LIBS AND loader_path)
  set_property(TARGET fjschema APPEND PROPERTY INSTALL_RPATH "${loader_path}")
  if(FJSCHEMA_BUILD_CLI)
    set_property(TARGET fjschema_cli APPEND PROPERTY INSTALL_RPATH "${loader_path}/../lib")
  endif()
endif()
# Separately installed dependencies may be outside the system search path.
# CMake omits link paths inside the source tree, including local test prefixes.
get_target_property(fyajl_imported fYAJL::fyajl IMPORTED)
get_target_property(fyajl_type fYAJL::fyajl TYPE)
if(fyajl_imported AND fyajl_type STREQUAL "SHARED_LIBRARY")
  if(BUILD_SHARED_LIBS)
    set_property(TARGET fjschema APPEND PROPERTY INSTALL_RPATH "$<TARGET_FILE_DIR:fYAJL::fyajl>")
  endif()
  if(FJSCHEMA_BUILD_CLI)
    set_property(TARGET fjschema_cli APPEND PROPERTY INSTALL_RPATH "$<TARGET_FILE_DIR:fYAJL::fyajl>")
  endif()
endif()
set_property(TARGET fjschema PROPERTY INSTALL_RPATH_USE_LINK_PATH TRUE)
if(FJSCHEMA_BUILD_CLI)
  set_property(TARGET fjschema_cli PROPERTY INSTALL_RPATH_USE_LINK_PATH TRUE)
  install(TARGETS fjschema_cli RUNTIME DESTINATION bin)
endif()

install(TARGETS fjschema EXPORT fJSchemaTargets
  ARCHIVE DESTINATION lib
  LIBRARY DESTINATION lib
  RUNTIME DESTINATION bin
  INCLUDES DESTINATION lib)
install(DIRECTORY "${CMAKE_CURRENT_BINARY_DIR}/mod/" DESTINATION lib
  FILES_MATCHING PATTERN "*.mod" PATTERN "*.MOD")
install(FILES LICENSE DESTINATION share/licenses/fJSchema)
install(FILES fjschema-meta-schema.json DESTINATION share/fjschema)
set(adapter_dir share/fjschema/adapters/parameter-list)
install(FILES adapters/parameter-list/ParameterListAdapter.cmake DESTINATION "${adapter_dir}")
install(FILES adapters/parameter-list/src/parameter_list_schema_adapter.F90
  DESTINATION "${adapter_dir}/src")

set(config_dir lib/cmake/fJSchema)
install(EXPORT fJSchemaTargets NAMESPACE fJSchema:: DESTINATION "${config_dir}")
configure_package_config_file(
  "${CMAKE_CURRENT_LIST_DIR}/fJSchemaConfig.cmake.in"
  "${CMAKE_CURRENT_BINARY_DIR}/fJSchemaConfig.cmake"
  INSTALL_DESTINATION "${config_dir}")
write_basic_package_version_file(
  "${CMAKE_CURRENT_BINARY_DIR}/fJSchemaConfigVersion.cmake"
  COMPATIBILITY SameMajorVersion)
install(FILES
  "${CMAKE_CURRENT_BINARY_DIR}/fJSchemaConfig.cmake"
  "${CMAKE_CURRENT_BINARY_DIR}/fJSchemaConfigVersion.cmake"
  "${CMAKE_CURRENT_LIST_DIR}/fJSchemaPCRE2.cmake"
  DESTINATION "${config_dir}")
