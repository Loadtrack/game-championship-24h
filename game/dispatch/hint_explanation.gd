extends RefCounted

const COLORS := ["красный", "синий", "зелёный", "сиреневый"]
const TO_COLORS := ["красному", "синему", "зелёному", "сиреневому"]
const GENERAL := "После этого выезда рейс ещё можно выиграть."


static func describe(position: DispatchRoute, plan: Array[int]) -> String:
	if plan.is_empty():
		return ""
	var bus := plan[0]
	var color := position.layout.colors[bus]
	var trial := position.copy_position()
	trial.dock(bus, false)
	# If the suggested bus is first in the bay order for this ticket, it
	# keeps that priority until its seats fill or the ticket color changes.
	var first := 0
	if trial.next_boarding_bus() == bus:
		for ticket in position.queue:
			if position.layout.tickets[ticket] != color or first == position.layout.capacities[bus]:
				break
			first += 1
	trial.settle_boarding()
	var departed := not trial.bays.has(bus)
	var free_before := position.bays.count(DispatchRoute.EMPTY)
	if free_before == 1 and first == 2 and departed:
		return "У перрона одно место. Этот %s заберёт двух первых пассажиров и сразу уедет." % COLORS[color]
	# Favor the bus that can serve the head of the line. The search may
	# schedule another safe move before sending that newly unblocked bus.
	if not trial.queue.is_empty():
		var wanted := trial.layout.tickets[trial.queue.front()]
		for next in plan.slice(1):
			if wanted == trial.layout.colors[next] and _opens(position, trial, next):
				return _exit_text(color, wanted)
	if plan.size() > 1 and _opens(position, trial, plan[1]):
		return _exit_text(color, position.layout.colors[plan[1]])
	if trial.bays.count(DispatchRoute.EMPTY) > free_before:
		return "После посадки у перрона станет больше свободных мест."
	if first > 0:
		var riders := "первого пассажира" if first == 1 else "первых %d пассажиров" % first
		return "Этот %s заберёт %s%s." % [COLORS[color], riders, " и сразу уедет" if departed else ""]
	return GENERAL


static func _opens(before: DispatchRoute, after: DispatchRoute, bus: int) -> bool:
	return before.clearance(bus) != DispatchRoute.EMPTY and after.clearance(bus) == DispatchRoute.EMPTY


static func _exit_text(color: int, target: int) -> String:
	return "%s освободит выезд %s." % [COLORS[color].capitalize(), TO_COLORS[target]]
