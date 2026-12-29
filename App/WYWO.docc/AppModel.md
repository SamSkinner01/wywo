# ``AppModel``

## Topics

### Loading and refreshing

- ``init()``
- ``becameActive()``
- ``refresh(catchUp:)``
- ``hasSharedFiles``
- ``message``

### Trips and the log

- ``trips``
- ``regularTrips``
- ``trip(_:)``
- ``records``
- ``openRecords``
- ``openRecord(for:)``
- ``events``
- ``skippedEventFiles``
- ``journey``
- ``timeBack``
- ``passportWeeks(in:)``

### What the screen shows

- ``cover``
- ``coverClosed(_:)``
- ``currentOut``
- ``isRunning(_:)``
- ``isManualTripRunning``
- ``endEarlyRequest``

### Show me around and For testing

- ``tour``
- ``offerTourIfNew()``
- ``startTour()``
- ``nextTourStep()``
- ``endTour()``
- ``showsTesting``
- ``checkForTesting()``

### Permissions

- ``ScreenTimeAccess``
- ``access``
- ``hasScreenTimeAccess``
- ``ensureScreenTimeAccess()``
- ``requestNotifications()``
- ``notificationStatus``

### Going out

- ``startManualTrip(until:)``
- ``manualSelection``
- ``manualWebsites``
- ``manualUnlockRule``
- ``isEmpty(_:websites:)``
- ``isOverLimit(_:)``
- ``overLimitText``

### Regular trips

- ``saveRegularTrip(_:)``
- ``setTrip(_:on:)``
- ``deleteRegularTrip(_:)``
- ``describe(_:)-(RegularSchedule.Problem)``
- ``describe(_:)-(Error)``

### Getting back in early

- ``openEndEarly(tripID:)``
- ``endEarly(_:method:)``
- ``endEarlyWithTag(_:)``
- ``endEarlyWithCode(_:payload:)``
- ``emergencyExitsLeft(now:)``
- ``canUseEmergencyExit(now:)``
- ``canUse(_:)``
- ``pairFirstText(_:)``
- ``tripsNeedingLast(_:)``
- ``pairScannedCode(_:)``
- ``pairedCode(forScanned:)``
- ``lastNFCProblem``
- ``unlimitedEmergencyExits``
- ``waitLength``
- ``waitEnd(for:)``
- ``startWait(for:)``
- ``cancelWait(for:)``
- ``shieldButtonOpensApp``

### Tags and codes

- ``canUseNFC``
- ``pairTag()``
- ``pairCode(token:)``
- ``rename(_:to:)``
- ``forget(_:)``
- ``pairedTags``
- ``pairedCodes``
- ``pairedTagCount``
- ``pairedCodeCount``
- ``hasPairedCode``
- ``pairedKeys(for:)``
- ``chosenKeys(for:)``
- ``tripsChoosingOnly(_:)``

### For testing

- ``registered``
