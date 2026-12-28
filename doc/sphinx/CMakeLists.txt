add_custom_target(fjschema-doc ALL
  COMMAND "${SPHINX_EXECUTABLE}" -W -b html
          -d "${PROJECT_BINARY_DIR}/doctrees"
          "${CMAKE_CURRENT_SOURCE_DIR}" "${PROJECT_BINARY_DIR}/html"
  COMMAND "${SPHINX_EXECUTABLE}" -W -b man
          -d "${PROJECT_BINARY_DIR}/man-doctrees"
          "${CMAKE_CURRENT_SOURCE_DIR}" "${PROJECT_BINARY_DIR}/man"
  VERBATIM
)
install(FILES "${PROJECT_BINARY_DIR}/man/fjschema.1" DESTINATION share/man/man1)
