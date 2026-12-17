# Practice Gesture Recognition Readiness

## Current status

The frontend contains MediaPipe Hand Landmarker for locating 21 hand points. This is a detector, not a Kitabah letter classifier. The earlier Alif prototype that treated the generic `Thumb_Up` category as a Kitabah match has been removed because that category does not establish an Alif match.

No labeled IsyaratQu gesture dataset, application validation report, or approved decision threshold exists. The five requested pilot labels are Alif, Ba, Ta, Jim, and Dal; they do not settle the complete curriculum inventory in BRD OPEN-02. Harakat and moving gestures need their own labeled temporal samples. The learner UI may report hand visibility, but must not report a matching or incorrect sign. Backend practice sessions remain `not_assessed`, consistent with BRD S-L06, NFR-04, and NFR-11.

The BRD records a 90.8% result for a proof of concept with 120 trials by one hearing performer. That result is not evidence that this application can assess all hijaiyah letters or harakat, and must not be used as an application accuracy claim or acceptance threshold.

## Prerequisites before assessment work

1. Approve the inventory of classes and material-to-label mappings. Use the approved learning materials and references as the authority; do not infer a complete class list from filenames or database contents. BRD OPEN-02 remains unresolved.
2. Use the development-only in-memory collector in `frontend/lib/app/practice/kitabah_sample_collector.dart` for explicitly consented adult participants. It stores derived landmark coordinates only, requires a pseudonymous performer code and material ID, supports export for a controlled local test workflow, and can clear its in-memory samples. It is not called by ordinary learner practice and does not persist data automatically.
3. Record label definitions and annotation guidance for hand shape, orientation, movement, and any relevant timing. Have qualified reviewers verify labels against the approved Kitabah references, including image orientation.
4. The requested pilot minimum is three consenting adult performers with ten repetitions of each of the five labels per performer. Collect examples across devices, lighting conditions, and camera positions. This pilot minimum is for feasibility only, not production validation. Keep raw media out of ordinary practice and define access, retention, and deletion controls for any separately approved research dataset.
5. Split train, validation, and test data by performer, not by adjacent frames from the same recording. Keep the final test set isolated until model selection is complete.
6. Evaluate per-class precision/recall, confusion between visually similar classes, calibration, abstention behavior, and performance across performers and capture conditions. Report sample counts and uncertainty; a single overall accuracy is insufficient.
7. Select and document an operating threshold from validation evidence. When evidence is ambiguous or confidence is below that threshold, return “Belum Dapat Dinilai”; do not label the learner wrong.
8. Document the model version, dataset provenance, preprocessing, orientation convention, supported classes/platforms, known limitations, and reproducible test results before integration.

## Integration constraints

- Bind inference to the selected published material ID and its approved class mapping; never infer a target from display text alone.
- Keep camera frames in memory for inference. Do not upload or persist raw learner images/video by default.
- Preserve the current API authorization and ownership checks. Any assessed result must be computed by the trusted inference implementation and must not accept a score supplied by the frontend.
- Keep practice as activity-only with `not_assessed` until the model and its validation are approved. Do not change the database enum or API contract to imply assessment is available.
- The current non-web camera implementation is an unavailable-platform stub, so Android camera inference is not established by this Flutter frontend snapshot.

## Readiness decision

**Not ready for automatic assessment.** A generic hand landmark detector and an in-memory sample collector are available, but no labeled Kitabah dataset, trained classifier, calibrated threshold, or application validation evidence exists. The learner practice flow remains activity-only and does not transmit landmark samples or camera frames.
