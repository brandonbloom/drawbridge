# ``Publication``

Compare a proposed artifact to the last local receipt and an observation of the destination.

## Overview

The fixture runner reconstructs the plan in a local write transaction and validates
the supplied approval digest before invoking the destination. An approval binds
the user to one proposal. It does not authenticate the caller.

A simulated delivery advances only the simulation baseline. A folder delivery
creates a new immutable object, or reconciles an identical one after an interrupted
write. A receipt describes that operation and says nothing about future edits.

## Topics

### Planning

- ``Artifact``
- ``Plan``
- ``Change``
- ``Observation``

### Delivery

- ``Destination``
- ``Discard``
- ``Folder``
- ``Outcome``
- ``PublicationError``
