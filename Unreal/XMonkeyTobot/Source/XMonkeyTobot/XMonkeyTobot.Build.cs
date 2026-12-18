using UnrealBuildTool;

public class XMonkeyTobot : ModuleRules
{
	public XMonkeyTobot(ReadOnlyTargetRules Target) : base(Target)
	{
		PCHUsage = PCHUsageMode.UseExplicitOrSharedPCHs;

		PublicIncludePaths.Add(ModuleDirectory);

		PublicDependencyModuleNames.AddRange(new string[]
		{
			"Core", "CoreUObject", "Engine", "InputCore",
			"Slate", "SlateCore", "ApplicationCore",
			"AIModule", "AssetRegistry"
		});
	}
}
