#!/usr/bin/env python3

# msgfmt keeps the translatable="..." attributes from the source XML in the
# merged output. AppStream only permits xml:lang on description markup, so this
# build-time marker must be removed from the installed metadata.

import re
import sys

source, destination = sys.argv[1:3]

with open(source, encoding="utf-8") as input_file:
    contents = input_file.read()

contents = re.sub(r'\s+translatable="[^"]*"', "", contents)

with open(destination, "w", encoding="utf-8") as output_file:
    output_file.write(contents)
