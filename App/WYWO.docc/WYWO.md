# ``WYWO``

The app target and the code in `Shared/` that it compiles in: the app's state, its screens and design system, and how trips are registered, blocked and recorded.

## Overview

The app is one SwiftUI scene. ``AppModel`` holds the app's state and performs every action: it loads the shared files, catches up on anything the monitor missed, and starts, changes and ends trips. ``Journey`` works out earned days, stamps, place visits and the screen to show after a trip from the trip log. Screens read both from the environment, and ``RootView`` decides which full-screen ``Cover`` is showing.

The code in `Shared/` is compiled into the app and into all three extensions, so it must be safe to run inside an extension and holds no user-facing text. ``TripEngine`` starts and ends trips, ``Schedules`` registers them with DeviceActivity, ``Shielding`` applies and lifts the block, and ``SharedFiles`` reads and writes the App Group folder the four processes share.

These pages include internal declarations, because an app has no public API. Rules about days, stamps, places and letters live in the Core package, which has its own reference.

## Topics

### Essentials

- ``WYWOApp``
- ``AppDelegate``
- ``AppModel``
- ``Journey``
- ``RootView``
- ``Cover``
- ``AppInfo``

### Starting and ending trips

- ``TripEngine``
- ``Schedules``
- ``Shielding``
- ``ReturnRequest``
- ``EndEarlyRequest``
- ``MorningNotices``

### Shared files

- ``SharedFiles``
- ``SharedFilesChanged``
- ``SharedSettings``
- ``Profile``
- ``ProfileStore``
- ``TripConfig``
- ``TripConfigStore``
- ``RunStateStore``
- ``DayFileStore``
- ``UnlockKeys``
- ``PairedKey``
- ``Log``

### Letters

- ``Letters``
- ``LetterWriter``
- ``LetterStore``
- ``OnDeviceModel``
- ``PlaceTagger``

### Tags and codes

- ``NFCTagSession``
- ``QRCodeImage``

### Show me around

- ``Tour``
- ``TourStep``
- ``TourTarget``
- ``TourOverlay``
- ``TourTargetsKey``

### Goals, travelers and choosing

- ``TravelersScreen``
- ``GoalsEditor``
- ``GoalField``
- ``GoalIdeas``
- ``GoalScreen``
- ``ChooseAppsButton``
- ``WebsitesButton``
- ``WebsitesSheet``

### Passport and regular trips

- ``PassportFlow``
- ``StampCell``
- ``DayLetterSheet``
- ``TripsScreen``
- ``TripEditor``
- ``TripDraft``
- ``DayPicker``
- ``TimeField``
- ``UnlockRulePicker``
- ``UnpairedRuleNote``
- ``UnlockKeyPicker``

### During and after a trip

- ``OutScreen``
- ``GetBackInScreen``
- ``ResumeButton``
- ``CodeScanner``
- ``ReturnFlow``
- ``TurningCard``
- ``LetterFront``
- ``PlacePhoto``
- ``StampPage``
- ``HoldToStampButton``
- ``TravelerStampScreen``

### Settings

- ``SettingsScreen``
- ``SettingsRoute``
- ``SettingsWhoScreen``
- ``SettingsRowLabel``
- ``Website``
- ``TagsScreen``
- ``CreditsScreen``

### Design system

- ``Poster``
- ``Heading``
- ``FieldLabel``
- ``FieldButtonLabel``
- ``Metrics``
- ``CardModifier``
- ``RowDivider``
- ``PrimaryButtonStyle``
- ``LinkButtonStyle``
- ``OptionButtonStyle``
- ``ChipButtonStyle``
- ``InkToggleStyle``
- ``DimWhenDisabled``
- ``FlowLayout``
- ``Message``

### Drawings and stamps

- ``Drawings``
- ``VectorDrawing``
- ``VectorShape``
- ``VectorImage``
- ``TravelerImage``
- ``StampView``
- ``StampArt``
- ``StampArtwork``
- ``Thunk``

### Text

- ``DurationText``
- ``ScheduleText``
- ``SelectionText``
- ``WebsitesText``
- ``UnlockRuleText``

### For testing

- ``SampleData``
- ``EventLogView``
- ``LetterLab``
- ``RegisteredSchedule``
