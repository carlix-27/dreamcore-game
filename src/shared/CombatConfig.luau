-- Only the server reads these values when deciding whether an attack succeeds.
-- Keeping them in a ModuleScript makes balancing straightforward without trusting
-- values supplied by a client.
return {
	AttackCooldown = 0.7,
	Damage = 20,
	Range = 8,
	MaxTargetAngleDegrees = 70,
	RequireLineOfSight = true,
}
