# frozen_string_literal: true

require "mkmf"

# clay.h is vendored (pinned release) next to this file.
$INCFLAGS << " -I$(srcdir)/vendor"
$CFLAGS << " -Wall -Wno-unused-parameter -Wno-missing-field-initializers"

create_makefile("clayrb/clayrb_core")
