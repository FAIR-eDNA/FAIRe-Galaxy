# Khapra beetle: details of the qPCR assays from the paper

The Dryad README gives the primers, probes and cycling conditions, but not where the assays come from, their limits of detection, how a detection was called or why field controls amplified. These notes give those details from the paper, in our own words, for the FAIRe tools demonstration. They are not part of the published record.

The paper: Trujillo-González A, Thuo DN, Divi U, Sparks K, Wallenius T, Gleeson D (2022) Detection of khapra beetle environmental DNA using portable technologies in Australian biosecurity. Frontiers in Insect Science 2: 795379. https://doi.org/10.3389/finsc.2022.795379 (CC BY 4.0).

## The two TaqMan assays

The Olson assay (Olson et al. 2014) amplifies a 248 bp fragment of the mitochondrial 16S rRNA gene with the forward primer der16SF4 (CTAAAATTGAAAATTTCTATACT) and the reverse primer der16SR1 (CTAGCCTGCTCCCTGATTGA). The authors modified its probe, P1 (TGACTGTGCGAAGGTAGCAT), from the original sequence.

The Furui assay (Furui et al. 2019) amplifies an 83 bp fragment of the mitochondrial ND6 gene with the forward primer Furui F (CAGCCTTATATGACTTCTCATACC) and the reverse primer Furui R (GATTTCATGTTGGGAATGATG). Its probe is Furui P (GCAAATGGTGGCGAGTGTTGTC).

Both probes carry FAM as the reporter dye and QSY as the quencher.

## Limits of detection

The limit of detection of each assay came from a standard curve of synthetic gBlock gene fragments (double-stranded DNA from Integrated DNA Technologies) designed for that assay, diluted from 10^7 to 1 copy/µL, each run six times. The limit is the lowest dilution that amplified in all six runs: 100 copies/µL for the Olson assay and 10 copies/µL for the Furui assay. The paper gives no limit of quantification. The standard curves were run on the ViiA 7 (efficiency 93% for the Olson assay and 91% for the Furui assay). The Franklin could not run standard curves, so the ViiA 7's limits and baseline were used for it too, and its reaction efficiency was not measured (A. Trujillo-González, pers. comm., December 2026).

## Number of cycles

The paper gives 50 cycles for the Olson assay and 45 for the Furui assay. On the ViiA 7 both assays ran 55 cycles, as the instrument's run files show (Olson: 95 °C for 10 min, then 55 cycles of 95 °C for 20 s, 50 °C for 1 min and 72 °C for 30 s; Furui: 95 °C for 10 min, then 55 cycles of 95 °C for 20 s and 60 °C for 20 s), so Cq values up to 54.1 are real measurements, not extrapolated (A. Trujillo-González, pers. comm., December 2026).

## Calling a detection

A replicate was positive when its amplification curve crossed a common fluorescence threshold, set in each qPCR run from the positive controls. The paper gives no fixed quantification cycle threshold for either assay. Replicates that amplified beyond the limit of detection were checked by Sanger sequencing. The paper's Table 2 counts every replicate that amplified as positive. The authors have since advised that all amplification past the Ct at the limit of detection (48.17 for the Olson assay, 40.78 for the Furui assay) was found by sequencing to be artefact (A. Trujillo-González, pers. comm., December 2026). This example follows the authors' later rule, so it differs from the paper. A sample is detected for an assay when at least one replicate amplified at or below the Ct at the limit of detection. On the ViiA 7, 46 sample and assay pairs that Table 2 counts as detected amplified only past that Ct, so they are not detected here: 33 samples (17 detected become 7 for Olson, 26 become 3 for Furui), 9 extractions of the Kambah positive-control dust and 4 field controls. The Franklin results do not change. The FAIRe tools count any amplification as a detection, as the paper does, so a workbook built in Galaxy or the FAIRe tools app has the paper's counts; `dev/faire_mapper_khapra/apply_lod.py` applies the authors' rule to it. ampData keeps every reaction and its Cq either way.

## Field controls

Positive detections were common in the field negative controls (12.3% at Tuggeranong and 50% at Fyshwick). The authors attribute this mostly to contaminated vacuum cleaners. At Fyshwick the vacuum cleaner had been used in a separate khapra beetle response three days before. At Tuggeranong the vacuum cleaners were not sterilised between sampling grids.

## Licence

Dryad publishes every dataset under the Creative Commons Zero (CC0 1.0) waiver: http://creativecommons.org/publicdomain/zero/1.0/legalcode

## References

Furui S, Miyanoshita A, Imamura T, Minegishi Y, Kokutani R (2019) Qualitative real-time PCR identification of the khapra beetle, Trogoderma granarium (Coleoptera: Dermestidae). Applied Entomology and Zoology 54: 101-107.

Olson RLO, Farris RE, Barr NB, Cognato AI (2014) Molecular identification of Trogoderma granarium (Coleoptera: Dermestidae) using the 16s gene. Journal of Pest Science 87: 701-710.
