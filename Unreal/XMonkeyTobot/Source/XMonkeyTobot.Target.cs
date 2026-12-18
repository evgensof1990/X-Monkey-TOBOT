using UnrealBuildTool;

public class XMonkeyTobotTarget : TargetRules
{
	public XMonkeyTobotTarget(TargetInfo Target) : base(Target)
	{
		Type = TargetType.Game;
		DefaultBuildSettings = BuildSettingsVersion.Latest;
		IncludeOrderVersion = EngineIncludeOrderVersion.Latest;
		ExtraModuleNames.Add("XMonkeyTobot");
	}
}
