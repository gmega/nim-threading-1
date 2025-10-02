# Example 1: A task blocking the Chronos thread and causing deadlines to be missed.

import os
import osproc
import pkg/chronos
import pkg/chronos/threadsync
import pkg/taskpools

proc timeSensitiveTask() {.async.} =
  const deadline = 2.seconds
  while true:
    var start = Moment.now()
    await sleepAsync(1.seconds)
    if (Moment.now() - start) >= deadline:
      echo "Deadline missed!"
    else:
      echo "Deadline met!"

proc blockingTask() =
  sleep(2000)
  echo "Blocking task finished."

proc main() {.async.} =
  asyncSpawn timeSensitiveTask()
  while true:
    blockingTask()
    # yields or we won't even see we're choking timeSensitiveTask
    await idleAsync()

waitFor main()





