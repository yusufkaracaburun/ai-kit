# Mode `machine`

Find out why this computer is slow or full, and say so honestly, also when the answer is that nothing is wrong. Mostly diagnosis: measuring is free, each change needs the owner's GO.

Written for macOS with Docker Desktop. Other systems: measure and report, change nothing.

## 1. Baseline, read-only

Take all of it before you judge. Take it while the problem is there: numbers from a quiet moment say nothing about the busy one.

| What | Command |
| ---- | ------- |
| Load against cores | `uptime`, `sysctl -n hw.ncpu` |
| Memory pressure | `sysctl -n kern.memorystatus_vm_pressure_level` (1 normal, 2 warning, 4 critical) |
| Swap in use | `sysctl -n vm.swapusage` |
| Swap activity | `vm_stat -c 6 1`, columns `swapins` and `swapouts`; skip the first row, it holds totals since boot |
| Largest processes | `top -l 1 -o mem -n 25 -stats pid,ppid,mem,cmprs,command` |
| Memory per app | the command below |
| Docker VM | the `mem` of `com.apple.Virtua` in `top` (it cuts the name `com.apple.Virtualization.VirtualMachine`); another app's VM can have the same name |
| Containers | `docker stats --no-stream`, add up the memory column |
| Docker limit | `docker info --format '{{.MemTotal}}'` (bytes) |
| Docker disk | `docker system df`, `-v` for the detail |
| Disk | `df -h /System/Volumes/Data` |
| Heavy-run queue | `loadmaster status --all`, `loadmaster report --since 7d` |
| Leftover processes | `ps -axo pid,ppid,etime,rss,command`, those with parent 1 |

```bash
ps -axo rss=,comm= | awk '{r=$1; $1=""; n=$0
  if (match(n, /[^\/]+\.app\//)) n=substr(n, RSTART, RLENGTH-5); else sub(/.*\//, "", n)
  m[n]+=r} END {for (k in m) printf "%.1f GB %s\n", m[k]/1048576, k}' | sort -rn | head -15
```

Use it to rank apps, not to add them up.

Never run `memory_pressure` with `-l` or `-p`: those options create real memory pressure.

## 2. Judge

- **Load above the cores** is a CPU problem, not a memory one. Name the processes. `loadmaster status` says how much of it comes from outside its queue. Its capacity is a choice of the owner: report queue waits and overload, propose, never change it unasked.
- **Swap in use is not a problem by itself.** macOS keeps swap allocated after the need is gone. Normal pressure and no steady swap activity means memory is fine now, and purging or restarting to empty swap gains nothing. Steady `swapouts` with pressure 2 or 4 is a real shortage.
- **The Docker VM keeps memory it once took.** A large VM next to small containers is that. Pruning does not shrink it. The levers are the memory limit (Settings, VM resources; needs a restart of Docker Desktop) and Resource Saver, which stops the VM when no container has run for a while. Set the limit above the containers' peak, not above their quiet sum, or they get killed for lack of memory.
- **Build cache, images and stopped containers are disk, not memory.** Say which of the two the user lacks before you offer a prune.
- **Parent 1 does not mean leftover.** On macOS every app and system service has it. A leftover is a development process (test runner, dev server, browser of a test run) whose session or project is gone. Check its age and working directory (`lsof -a -p <pid> -d cwd`).

Say which measure is out of bounds and why. None: report the numbers and stop.

## 3. Act, one GO per item

Ask per item with `AskUserQuestion`: what it gains in GB or load, what stops working and for how long, and how to undo it. The advised item first. One GO covers one item. Never do two at once: the numbers must show which one helped.

Before any item that touches Docker or a process another session may use, ask the other sessions and people that use it, and wait. No answer, or one is busy: do not do it, and list it under "Proposed, not done".

- **Quit an app or a process.** One you started: stop it. Any other, a leftover too: only after GO, with its normal quit or stop command first.
- **Lower the Docker limit, or restart Docker.** Before the restart:
  1. Save `docker ps -a`, and the running containers with their restart policy:

     ```bash
     docker ps -q | xargs docker inspect --format '{{.Name}} restart={{.HostConfig.RestartPolicy.Name}} rm={{.HostConfig.AutoRemove}}'
     ```

  2. Show both lists in the question. `rm=true` means the restart deletes that container and its anonymous volumes. A stopped container can go missing too: check each with `docker diff <name>` for data outside a volume. Whoever owns such data saves it first (`docker cp`), or there is no restart.
  3. After it, start every container on that list that is not running (`no` and `on-failure` do not come back by themselves), and compare `docker ps -a` with the saved one. One restart lost eight stopped containers, cause unknown.
- **Prune the build cache** (`docker builder prune`). Every project's next build is a cold one. Say so in the question.
- **Remove unused images by name, never with `docker image prune`:** prune takes whatever is unused at that moment, not the list the owner saw.
  1. Save `docker image ls --no-trunc`.
  2. Take off it every image a container uses, running or stopped, by ID and by name: `docker ps -aq | xargs docker inspect --format '{{.Image}} {{.Config.Image}}'`. A tag can have moved to a new image while the container still runs the old one.
  3. Take off every image built on this machine, and every one `docker manifest inspect <name:tag>` cannot find. Unsure is a keep.
  4. Show the rest. After GO, `docker image rm <name:tag>` one by one, only when its ID still matches the list, never with `-f`.
- **Unused volumes, last.** One can hold the only copy of data, also when its container is gone. List them with `docker volume ls -f dangling=true`; a stopped container still counts as a user. Look inside each one read-only, with an image that is already here:

  ```bash
  docker run --rm --pull never --network none --entrypoint ls -v <volume>:/v:ro <image> -la /v
  ```

  Only content a command can rebuild (package cache, `node_modules`, build output) goes on the removal list, with that command. Volumes with data, or unclear ones, go to the owner as a list: name, size, project, what is inside, last change. The owner chooses per volume, after a backup. After GO, `docker volume rm <name>`.
- **Lower the load.** Often the largest gain: fewer full test runs ([TESTS.md](TESTS.md), section 4) and the queue capacity, which the owner sets. Also fewer sessions at once, and heavy runs that go around the wrapper brought under it.

## 4. Compare

Take the numbers of step 1 again under similar use, and compare per item. Docker's memory grows back with use, so also measure after some normal work. No gain: say so and offer to undo it.

## Refuse

- Changing anything before the baseline.
- Removing a volume nobody looked into or the owner did not choose by name. Never `docker volume prune`, `docker rm -v` or a prune with `--volumes`.
- `docker system prune`, `docker container prune` and `docker compose down`. A stopped container may hold data, and it keeps its volumes and images marked as in use. The owner may choose to remove one container by name, after a look inside it and its volumes.
- Killing a process you did not start without asking, and `kill -9` as the first step.
- Emptying swap, `purge`, and "memory cleaner" apps as a fix.
- A change that needs `sudo`: name the command and let the owner run it.

## Report

```markdown
## Optimize: machine

<one sentence: what is overloaded and why, or that nothing is>

| Measure | Baseline | After | Difference |
| ------- | -------- | ----- | ---------- |
| Load (1, 5, 15 min) on <n> cores | | | |
| Memory pressure level | | | |
| Swap in use, swap-outs per second | | | |
| Docker VM, sum of containers, limit | | | |
| Docker disk: images, build cache, volumes | | | |
| Free disk | | | |
| Heavy-run queue: capacity, median and P90 wait | | | |

### Done, after GO
- <item>: <gain>, <what stopped working, what was started again>

### Proposed, not done
- <item>: <expected gain and cost>

### Not a problem
- <what looks wrong but is not, and why>

### Not checked
- <what was not measured, and why>
```
