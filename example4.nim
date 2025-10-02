# Example 4: Returning values in a shared heap array.

import concurrency/atomics
import os
import osproc
import random

import pkg/chronos
import pkg/chronos/threadsync
import pkg/taskpools

let
  pool = Taskpool.new(numThreads = countProcessors())

type Task = object
  signal: ThreadSignalPtr
  input*: seq[int]
  output*: ptr UncheckedArray[int]
  # Nimbus uses Atomic so I use Atomic. :-)
  success: Atomic[bool]

proc timeSensitiveTask() {.async.} =
  const deadline = 2.seconds
  while true:
    var start = Moment.now()
    await sleepAsync(1.seconds)
    if (Moment.now() - start) >= deadline:
      echo "Deadline missed!"
    else:
      echo "Deadline met!"

proc blockingTask(task: ptr Task) =
  sleep(2000)
  for i in 0 ..< task[].input.len:
    task[].output[i] = task[].input[i] * 2

  echo "Blocking task finished."
  task[].success.store(rand(1.0) >= 0.5)

  defer:
    let res = task[].signal.fireSync()
    if res.isErr:
      echo "Error firing signal."

proc main(input: seq[int]) {.async: (raises: [Exception]).} =
  asyncSpawn timeSensitiveTask()
  while true:
    var
      task = Task(
        signal: ThreadSignalPtr.new().get(),
        input: input,
        output: cast[ptr UncheckedArray[int]](
          allocShared(input.len * sizeof(int))),
      )

    defer:
      deallocShared(task.output)

    pool.spawn blockingTask(addr task)
    await task.signal.wait()

    if task.success.load():
      echo "Task succeeded! Result is:"
      for i in 0 ..< input.len:
        echo task.output[i]
    else:
      echo "Task failed!"

var input = @[1, 2, 3, 4, 5]

waitFor main(input)