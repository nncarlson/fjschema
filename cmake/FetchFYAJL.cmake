# SPDX-License-Identifier: MIT

set(FJSCHEMA_FYAJL_PROVIDER AUTO CACHE STRING "How to obtain fYAJL")
set_property(CACHE FJSCHEMA_FYAJL_PROVIDER PROPERTY STRINGS AUTO SYSTEM FETCH)

if(NOT FJSCHEMA_FYAJL_PROVIDER MATCHES "^(AUTO|SYSTEM|FETCH)$")
  message(FATAL_ERROR "FJSCHEMA_FYAJL_PROVIDER must be AUTO, SYSTEM or FETCH")
endif()

if(TARGET fYAJL::fyajl)
  message(STATUS "fJSchema: using existing fYAJL::fyajl")
  return()
endif()

if(FJSCHEMA_FYAJL_PROVIDER STREQUAL "SYSTEM")
  find_package(fYAJL 2.0 CONFIG REQUIRED)
elseif(FJSCHEMA_FYAJL_PROVIDER STREQUAL "AUTO")
  find_package(fYAJL 2.0 CONFIG QUIET)
endif()

if(FJSCHEMA_FYAJL_PROVIDER STREQUAL "SYSTEM" AND NOT TARGET fYAJL::fyajl)
  message(FATAL_ERROR "SYSTEM requires an installed fYAJL::fyajl target")
endif()

if(TARGET fYAJL::fyajl)
  message(STATUS "fJSchema: using installed fYAJL ${fYAJL_VERSION} from ${fYAJL_DIR}")
  return()
endif()

include(FetchContent)
if(POLICY CMP0135)
  cmake_policy(SET CMP0135 NEW)
endif()
FetchContent_Declare(fyajl
  URL https://github.com/nncarlson/fyajl/releases/download/v2.1.1/fyajl-2.1.1.tar.gz
  URL_HASH SHA256=fe0277c03722ef3f6898a18ab2c51e4309d07fd8adc2a840a15be5dcaaf57bc1)

# Install a fetched dependency alongside fJSchema.
set(FYAJL_ENABLE_INSTALL ON)
FetchContent_MakeAvailable(fyajl)
message(STATUS "fJSchema: building fYAJL from ${fyajl_SOURCE_DIR}")
