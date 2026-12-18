using UnrealBuildTool;

public class XMonkeyTobotEditorTarget : TargetRules
{
	public XMonkeyTobotEditorTarget(TargetInfo Target) : base(Target)
	{
		Type = TargetType.Editor;
		DefaultBuildSettings = BuildSettingsVersion.Latest;
		IncludeOrderVersion = EngineIncludeOrderVersion.Latest;
		ExtraModuleNames.Add("XMonkeyTobot");
	}
}
