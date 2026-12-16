// SPDX-License-Identifier: BSD-2-Clause
// Swift concurrency and the Dispatch overlay run on libdispatch (cooperative queues, swift job SPI).  Same output with Apple's library and with ours.
import Dispatch
import Foundation

actor Counter { var n = 0; func add(_ v: Int) { n += v } }

@main struct T {
	static func main() async {
		let c = Counter()
		await withTaskGroup(of: Void.self) { g in
			for i in 0..<1000 { g.addTask { await c.add(i) } }
		}
		print("actor and task group", await c.n)
		async let a = (1...100).reduce(0, +)
		async let b = Task.detached(priority: .utility) { 7 * 6 }.value
		print("async let", await a, await b)
		try? await Task.sleep(nanoseconds: 30_000_000)
		print("sleep")
		await MainActor.run { print("main actor on main thread", Thread.isMainThread) }
		let q = DispatchQueue(label: "org.pearos.swift", attributes: .concurrent)
		let group = DispatchGroup()
		var total = 0
		for i in 0..<100 { q.async(group: group, flags: .barrier) { total += i } }
		await withCheckedContinuation { (k: CheckedContinuation<Void, Never>) in group.notify(queue: q) { k.resume() } }
		print("DispatchQueue and DispatchGroup", total)
		let timer = DispatchSource.makeTimerSource(queue: q)
		await withCheckedContinuation { (k: CheckedContinuation<Void, Never>) in
			var ticks = 0
			timer.schedule(deadline: .now(), repeating: .milliseconds(5))
			timer.setEventHandler { ticks += 1; if ticks == 3 { timer.cancel(); k.resume() } }
			timer.resume()
		}
		print("DispatchSource timer")
		DispatchQueue.concurrentPerform(iterations: 8) { _ in }
		print("done")
	}
}
