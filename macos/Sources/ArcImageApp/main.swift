import ArcImageCore
import Darwin

if FinderQuickActionsManager.runHeadlessIfRequested(arguments: CommandLine.arguments) {
    exit(0)
}

ArcImageMacApp.main()
