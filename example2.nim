# Example 2: A no-input, no-output background task.

import os
import osproc

import pkg/chronos
import pkg/chronos/threadsync
import pkg/taskpools

let
  pool = Taskpool.new(numThreads = countProcessors())
  signal = ThreadSignalPtr.new().get()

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

  defer:
    let res = signal.fireSync()
    if res.isErr:
      echo "Error firing signal."

proc main() {.async.} =
  asyncSpawn timeSensitiveTask()
  while true:
    pool.spawn blockingTask()
    await signal.wait()

waitFor main()





