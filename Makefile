# Copyright (c) 2024-2026 Johannes Overmann
#
# Distributed under the Boost Software License, Version 1.0.
# (See accompanying file LICENSE or copy at https://www.boost.org/LICENSE_1_0.txt)

TARGET = BLEScanner.app
default: $(TARGET)

$(TARGET):
	Scripts/package-app.sh
	@echo "Done."

clean:
	rm -rf .build $(TARGET)

test:
	swift test

.PHONY: clean default test $(TARGET)
