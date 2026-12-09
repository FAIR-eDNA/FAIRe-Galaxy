# Changelog

## [0.5] 2026-12-09

Renamed "FAIRe mapper 1: map sample information and make the review workbook" (FAIRe mapper 0.18.0). It
now also runs Find method details, and puts the review sheets of Map sample information, Find primers
and Find method details in one review workbook (Combine review sheets), so the reviewer downloads one
file and uploads it once. The methods can be a PDF, and the assay names can be given. The outputs are
the review workbook, the mapping report and the mandatory terms not yet covered; the column profile,
crosswalk, candidate primer pairs and additional checks stay in the history, hidden, and the last two
are also sheets of the review workbook. The datasets to use are renamed to say what they are for, and a
report says what to do next.

## [0.4] 2026-12-08

Renamed "FAIRe mapper: map sample information and find primers", after the FAIRe mapper's tools
were renamed (Map sample information, Find primers).

## [0.3] 2026-11-13

Added the *review sheet* output (FAIRe mapper 0.7.2): the proposed terms laid out for a person to
review, with Accept, Reject or Change for each column. *things to decide* is now *additional checks to
make*.

## [0.2] 2026-11-12

Added the *things to decide* output: what only a person can decide before applying the mapping
(a sample name used twice, controls named but not marked, columns of notes, times with no time
zone), with what to do about each.

## [0.1] 2026-11-05

First version.
