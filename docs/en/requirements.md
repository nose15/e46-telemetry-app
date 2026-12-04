# Functional and non-functional requirements

> Polish version: [../pl/wymagania.md](../pl/wymagania.md)

Sources: `docs/` and the project chats in this repository. Requirements about screen layout, chart style, accessibility labels and UI interaction details are omitted.

## Functional requirements

| Id | Requirement |
| --- | --- |
| F1 | Automatic discovery of the peripheral device and establishing a GATT connection with it. |
| F2 | Subscription to temperature change notifications. |
| F3 | Assigning each sample a timestamp of the moment the application received it. |
| F4 | Presenting the current temperature and the course of the most recent samples, updated live. |
| F5 | Switching measurement recording on and off. |
| F6 | Saving the recorded samples together with their timestamps in the local database of the mobile device. |
| F7 | Presenting the list of finished measurement sessions and the temperature course in a selected session. |
| F8 | Automatically retrying the search and connection after the connection is lost or the device is not found. |
| F9 | Passing valid samples on to the presentation layer. |

## Non-functional requirements

| Id | Requirement |
| --- | --- |
| N1 | Establishing the connection according to the GATT server configuration. |
| N2 | Independence of the BLE connection and the data storage layer from the lifecycle of individual screens. |
| N3 | Writing samples to the database in batches, at fixed intervals. |
| N4 | Reducing the number of chart points while preserving the shape of the course for long measurement sessions. |
| N5 | Keeping the last temperature value, the collected samples and the recording state in case of an error. |
| N6 | A data interpretation error does not end the GATT session. |
| N7 | Maintaining at most one connection to the peripheral device and at most one open measurement session. |
| N8 | Committed database transactions are preserved after the application process is forcibly terminated. |
| N9 | The presentation layer does not communicate directly with the GATT client. |

## Out of scope

- Manual device selection from a list
- Writing GATT characteristics / handling more than one peripheral at a time
- Uploading, exporting or replicating the recording file
- Deleting, editing or renaming a recording from within the app
- A numeric limit on the phone-side latency (the subject of measurements in tests)
