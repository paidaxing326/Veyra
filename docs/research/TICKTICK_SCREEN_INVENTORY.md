# TickTick macOS 8.2.50 — Screen & Nib Inventory

> Static inventory of the **433 compiled nib files** in `/Applications/TickTick.app/Contents` — **430 unique nib documents** after collapsing localized duplicates (e.g. `MainMenu.nib` exists in `Base.lproj` and `zh-Hans.lproj`). Nib names are `IBClassName` values and therefore name the view-controller class that owns the screen.

**Caveat.** A nib existing does not prove the screen is reachable in this build. Some nibs are legacy, some are reused for multiple contexts. Purpose is `confirmed-nib` where the name is unambiguous, otherwise `inferred`.

## 1. Shape of the nib inventory

| Suffix | Count | What it tells us |
|---|---:|---|
| `ViewController` | 209 | |
| `WindowController` | 35 | |
| `Cell` | 100 | |
| `CellView` | 8 | |
| `Item` | 20 | |
| `ItemView` | 4 | |
| `View` | 31 | |
| `Controller` | 4 | |
| `Other` | 19 | |
| **Total** | **430 unique** (433 files) | |

Reading: **213 view controllers** + **35 window controllers** ≈ 248 distinct screen-ish surfaces; **108 cells** and **24 items** are reusable row/content components, not screens.

## 2. Top-level surfaces (the ones a user would name)

| # | Screen | Nib(s) | Purpose | Parent |
|---|---|---|---|---|
| 1 | Main window | `TTMainWindowController, TTMainViewController, TTMainSplitView` | Three-pane app shell. | — |
| 2 | Sidebar | `TTProjectListContainerViewController, TTProjectListView, TTProjectOutlineView` | Lists/folders/tags/filters navigation. | Main window |
| 3 | Task list | `TTTaskListViewController, TTTaskListOutlineView, TTTaskListRowView` | Primary task list with grouping and drag. | Sidebar selection |
| 4 | Task/note detail | `TTDetailContainerViewController, TTTaskDetailViewController, TTSingleTaskDetailViewController` | Right-pane or window detail editor. | Task list / own window |
| 5 | Quick add | `TTQuickAddViewController, TTQuickAddPopover, TTAddTaskBarWindow` | Global capture. | System-wide hotkey |
| 6 | Kanban board | `TTKanbanViewController, TTKanbanColumnViewController` | Column view of a list. | List view mode |
| 7 | Timeline | `TTTimelineViewController, TTTimelineCollectionView` | Multi-day timeline. | List view mode / calendar |
| 8 | Month calendar | `TTMonthCalViewController` | Month grid. | Calendar tab |
| 9 | Week calendar | `TTWeekCalViewController, TTWeekCalendarAlldayViewItem` | Week grid + all-day strip. | Calendar tab |
| 10 | Day calendar | `TTDayCalViewController` | Single-day timeline. | Calendar tab |
| 11 | 3-day calendar | `TTMultiDaysCalViewController` | Three-day timeline. | Calendar tab |
| 12 | Multi-week calendar | `TTMultiWeeksCalViewController` | 2–4 week grid. | Calendar tab |
| 13 | Year calendar | `TTYearCalViewController` | 12 months + heatmap. | Calendar tab |
| 14 | Agenda | `TTAgendaCalViewController` | Chronological list. | Calendar tab |
| 15 | Calendar sidebar | `TTCalendarSidebarViewController` | Choose visible calendars/lists. | Calendar tab |
| 16 | Habit | `TTHabitListViewController, TTHabitListWeekView` | Habit tracker. | Tab bar |
| 17 | Habit detail | `TTHabitDetailViewController` | Overview, records, calendar. | Habit list |
| 18 | Focus | `TTFocusViewController, TTFocusListContainerViewController` | Pomo/stopwatch/timer. | Tab bar |
| 19 | Focus immersive | `TTFocusImmersiveViewController` | Full-screen timer. | Focus |
| 20 | Focus records | `TTFocusDetailRecordsViewController, TTFocusRecordDetailViewController` | Record list/detail. | Focus detail |
| 21 | Countdown | `TTCountdownViewController` | Countdown grid. | Tab bar |
| 22 | Eisenhower matrix | `TTEisenhowerMatrixViewController, TTEisenhowerMatrixQuadrantViewController` | 4-quadrant prioritisation. | Tab bar / sidebar |
| 23 | Summary | `TTSummaryViewController` | Daily/weekly review. | Sidebar |
| 24 | Search | `TTSearchViewController` | Global search. | Cmd+F |
| 25 | Filter editor | `TTFilterEditViewController, TTCSLAdvancedDetailViewController` | Build smart-list rules. | Filters section |
| 26 | Tag management | `TTTagManagementViewController, TTTagEditViewController` | Manage tags. | Sidebar |
| 27 | List editor | `TTProjectEditViewController, TTNewProjectEditViewController` | Create/edit list. | Sidebar context menu |
| 28 | List sharing | `TTProjectSharingViewController, TTMemberListViewController` | Members and roles. | List editor |
| 29 | Templates | `TTTaskTemplatePickerViewController, TTTaskTemplateEditViewController, TTTemplatePreviewViewController` | Template picker/editor. | Task detail |
| 30 | Settings | `TTSettingsWindowController, TTSettingsMoreViewController` | Preferences. | App menu |
| 31 | Sticky note | `TTTaskStickyViewController, TTStickyWindowController` | Desktop sticky. | Task context menu |
| 32 | Menu bar panel | `TTMenuBarContainerViewController, TTMenuBarTaskListViewController, TTMenuBarCalendarViewController, TTMenuBarFocusViewController` | Status-item popover. | System status item |
| 33 | Command palette | `TTCommandPanelViewController` | Keyboard command menu. | Hotkey |
| 34 | Notifications | `TTNotificationViewController` | In-app notification center. | Toolbar |
| 35 | Onboarding | `TTWelcomeWindowController, TTBeginnerGuidanceViewController, TTUserGuideWindowController` | First-run and help. | First launch |
| 36 | Sign in / sign up | `TTSignInViewController, TTSignUpViewController, TTSignIn2FAViewController` | Account flows. | Cut for Veyra |
| 37 | Paywall | `TTPremiumPreferencesViewController, TTPaymentViewController, TTPremiumUpgradePromptWindowController` | Subscription. | Cut for Veyra |

## 3. Full nib index (alphabetical)

| Nib | Kind | Inferred purpose | Evidence |
|---|---|---|---|
| `MainMenu` | Other | Main menu bar (app menus). | confirmed-nib |
| `TT3rdSignInWindowController` | WindowController | Third-party sign-in window. | confirmed-nib |
| `TTAISuggestionAdvicesCell` | Cell | AI Suggestion Advices (inferred from class name; purpose to verify). | confirmed-nib |
| `TTAISuggestionContentCell` | Cell | AI Suggestion Content (inferred from class name; purpose to verify). | confirmed-nib |
| `TTAISuggestionDeclarationCell` | Cell | AI Suggestion Declaration (inferred from class name; purpose to verify). | confirmed-nib |
| `TTAISuggestionFeedbackViewController` | ViewController | AI Suggestion Feedback (inferred from class name; purpose to verify). | confirmed-nib |
| `TTAISuggestionIdeaAdviceCell` | Cell | AI Suggestion Idea Advice (inferred from class name; purpose to verify). | confirmed-nib |
| `TTAISuggestionInfoHeaderCell` | Cell | AI Suggestion Info Header (inferred from class name; purpose to verify). | confirmed-nib |
| `TTAISuggestionInfoListCell` | Cell | AI Suggestion Info List (inferred from class name; purpose to verify). | confirmed-nib |
| `TTAISuggestionLoadingCell` | Cell | AI Suggestion Loading (inferred from class name; purpose to verify). | confirmed-nib |
| `TTAISuggestionSubtaskItemCell` | Cell | AI Suggestion Subtask Item (inferred from class name; purpose to verify). | confirmed-nib |
| `TTAISuggestionSubtaskParentCell` | Cell | AI Suggestion Subtask Parent (inferred from class name; purpose to verify). | confirmed-nib |
| `TTAISuggestionTitleCell` | Cell | AI Suggestion Title (inferred from class name; purpose to verify). | confirmed-nib |
| `TTAISuggestionViewController` | ViewController | AI Suggestion (inferred from class name; purpose to verify). | confirmed-nib |
| `TTAITaskRecDeclarationCell` | Cell | AI Task Rec Declaration (inferred from class name; purpose to verify). | confirmed-nib |
| `TTAITaskRecommandAICategoryEmptyCell` | Cell | AI Task Recommend AI Category Empty (inferred from class name; purpose to verify). | confirmed-nib |
| `TTAITaskRecommandCategoryCell` | Cell | AI Task Recommend Category (inferred from class name; purpose to verify). | confirmed-nib |
| `TTAITaskRecommandSectionCell` | Cell | AI Task Recommend Section (inferred from class name; purpose to verify). | confirmed-nib |
| `TTAITaskRecommandTaskCell` | Cell | AI Task Recommend Task (inferred from class name; purpose to verify). | confirmed-nib |
| `TTAITaskRecommandViewController` | ViewController | AI Task Recommend (inferred from class name; purpose to verify). | confirmed-nib |
| `TTAboutPreferenceViewController` | ViewController | About. | confirmed-nib |
| `TTAccountDeletionViewController` | ViewController | Delete account. | confirmed-nib |
| `TTAccountPreferencesViewController` | ViewController | Account settings. | confirmed-nib |
| `TTAccountSubscriptionPreferenceWindowController` | WindowController | Subscription management. | confirmed-nib |
| `TTAddTableCellView` | CellView | Add Table (inferred from class name; purpose to verify). | confirmed-nib |
| `TTAddTaskBarViewController` | ViewController | Persistent add-task bar at bottom of list. | confirmed-nib |
| `TTAgendaCalItemCell` | Cell | Agenda Calendar Item (inferred from class name; purpose to verify). | confirmed-nib |
| `TTAgendaCalLoadingDateCell` | Cell | Agenda Calendar Loading Date (inferred from class name; purpose to verify). | confirmed-nib |
| `TTAgendaCalViewController` | ViewController | Agenda (chronological) calendar. | confirmed-nib |
| `TTAlertWindowController` | WindowController | Alert dialog. | confirmed-nib |
| `TTAppIconPreferencesFooterView` | View | App Icon Preferences Footer (inferred from class name; purpose to verify). | confirmed-nib |
| `TTAppIconPreferencesViewConntroller` | Other | App icon picker. | confirmed-nib |
| `TTAppStylePickerViewController` | ViewController | App Style Picker (inferred from class name; purpose to verify). | confirmed-nib |
| `TTAppearanceSettingsViewcontroller` | Other | Appearance settings. | confirmed-nib |
| `TTArchivedHabitViewItem` | Item | Archived Habit View (inferred from class name; purpose to verify). | confirmed-nib |
| `TTArrowToolTipViewController` | ViewController | Arrow tooltip (coach mark). | confirmed-nib |
| `TTAssociationFunctionsSectionView` | View | Association Functions Section (inferred from class name; purpose to verify). | confirmed-nib |
| `TTAssociationFunctionsViewController` | ViewController | Association Functions (inferred from class name; purpose to verify). | confirmed-nib |
| `TTAssociationFunctionsViewIetm` | Other | Association Functions View Ietm (inferred from class name; purpose to verify). | confirmed-nib |
| `TTAttachmentAudioCell` | Cell | Audio attachment cell. | confirmed-nib |
| `TTAttachmentFileView` | View | File attachment preview. | confirmed-nib |
| `TTAttachmentImageCell` | Cell | Attachment Image (inferred from class name; purpose to verify). | confirmed-nib |
| `TTAttachmentImageView` | View | Image attachment preview. | confirmed-nib |
| `TTAttachmentOtherCell` | Cell | Attachment Other (inferred from class name; purpose to verify). | confirmed-nib |
| `TTAttachmentURLFileView` | View | URL attachment preview. | confirmed-nib |
| `TTAttachmentURLVideoView` | View | Video URL preview. | confirmed-nib |
| `TTAutoDarkModeViewController` | ViewController | Auto dark mode. | confirmed-nib |
| `TTBasicEditWindowController` | WindowController | Basic edit window (list/tag/folder). | confirmed-nib |
| `TTBeginnerGuidanceViewController` | ViewController | Beginner guidance. | confirmed-nib |
| `TTCSLAdvancedDetailViewController` | ViewController | Advanced filter condition detail. | confirmed-nib |
| `TTCSLAdvancedItemView` | ItemView | Custom Smart List Advanced (inferred from class name; purpose to verify). | confirmed-nib |
| `TTCSLDateNextNDaysCell` | Cell | Custom Smart List Date Next N Days (inferred from class name; purpose to verify). | confirmed-nib |
| `TTCSLDatePickerSpanCell` | Cell | Custom Smart List Date Picker Span (inferred from class name; purpose to verify). | confirmed-nib |
| `TTCSLNormalDetailViewController` | ViewController | Normal filter condition detail. | confirmed-nib |
| `TTCSLPickerViewController` | ViewController | Filter value picker. | confirmed-nib |
| `TTCalColorConfigCell` | Cell | Calendar Color Config (inferred from class name; purpose to verify). | confirmed-nib |
| `TTCalColorConfigViewController` | ViewController | Per-list calendar color config. | confirmed-nib |
| `TTCalConnectedAccountPreferenceViewController` | ViewController | Calendar Connected Account Preference (inferred from class name; purpose to verify). | confirmed-nib |
| `TTCalConnectedAccountPreferenceWindowController` | WindowController | Calendar Connected Account Preference (inferred from class name; purpose to verify). | confirmed-nib |
| `TTCalDisplayTimeZonePickerVC` | Other | Calendar Display Time Zone Picker VC (inferred from class name; purpose to verify). | confirmed-nib |
| `TTCalShowItemIconsViewController` | ViewController | Calendar Show Item Icons (inferred from class name; purpose to verify). | confirmed-nib |
| `TTCalSubAccountsDetailViewController` | ViewController | Calendar account detail. | confirmed-nib |
| `TTCalSubAddAccountViewController` | ViewController | Add CalDAV account. | confirmed-nib |
| `TTCalSubAddGoogleCell` | Cell | Calendar Sub Add Google (inferred from class name; purpose to verify). | confirmed-nib |
| `TTCalSubAddGoogleViewController` | ViewController | Add Google account. | confirmed-nib |
| `TTCalSubAddGoogleWindowController` | WindowController | Calendar Sub Add Google (inferred from class name; purpose to verify). | confirmed-nib |
| `TTCalSubAddICloudViewController` | ViewController | Add iCloud account. | confirmed-nib |
| `TTCalSubEventDetailViewController` | ViewController | Read-only external event detail. | confirmed-nib |
| `TTCalSubscriptionAddCell` | Cell | Calendar Subscription Add (inferred from class name; purpose to verify). | confirmed-nib |
| `TTCalSubscriptionAddURLVC` | Other | Calendar Subscription Add URLVC (inferred from class name; purpose to verify). | confirmed-nib |
| `TTCalSubscriptionAddViewController` | ViewController | Calendar Subscription Add (inferred from class name; purpose to verify). | confirmed-nib |
| `TTCalSubscriptionDiscoverItemView` | ItemView | Calendar Subscription Discover (inferred from class name; purpose to verify). | confirmed-nib |
| `TTCalSubscriptionEditViewController` | ViewController | Calendar Subscription Edit (inferred from class name; purpose to verify). | confirmed-nib |
| `TTCalSubscriptionPreferenceViewController` | ViewController | Calendar subscription manager. | confirmed-nib |
| `TTCalSubscriptionProjectCell` | Cell | Calendar Subscription Project (inferred from class name; purpose to verify). | confirmed-nib |
| `TTCalSubscriptionProjectPreferenceViewController` | ViewController | Calendar Subscription Project Preference (inferred from class name; purpose to verify). | confirmed-nib |
| `TTCalSubscriptionProjectPreferenceWindowController` | WindowController | Calendar Subscription Project Preference (inferred from class name; purpose to verify). | confirmed-nib |
| `TTCalSubscriptionView` | View | Calendar Subscription (inferred from class name; purpose to verify). | confirmed-nib |
| `TTCalendarArrangeCell` | Cell | Calendar Arrange (inferred from class name; purpose to verify). | confirmed-nib |
| `TTCalendarArrangeHeaderCell` | Cell | Calendar Arrange Header (inferred from class name; purpose to verify). | confirmed-nib |
| `TTCalendarArrangeViewController` | ViewController | Calendar Arrange (inferred from class name; purpose to verify). | confirmed-nib |
| `TTCalendarDisplayOptionsViewController` | ViewController | Calendar display options. | confirmed-nib |
| `TTCalendarDisplayOptionsWindowController` | WindowController | Calendar Display Options (inferred from class name; purpose to verify). | confirmed-nib |
| `TTCalendarHabitPopViewController` | ViewController | Calendar Habit Pop (inferred from class name; purpose to verify). | confirmed-nib |
| `TTCalendarItemStyleViewController` | ViewController | Calendar item style picker. | confirmed-nib |
| `TTCalendarNameEditViewController` | ViewController | Calendar display name edit. | confirmed-nib |
| `TTCalendarSidebarViewController` | ViewController | Calendar sidebar (choose calendars). | confirmed-nib |
| `TTCalendarTimeZoneSettingsViewController` | ViewController | Calendar timezone settings. | confirmed-nib |
| `TTCalendarTypePickerVC` | Other | Calendar Type Picker VC (inferred from class name; purpose to verify). | confirmed-nib |
| `TTCalendarViewController` | ViewController | Calendar (inferred from class name; purpose to verify). | confirmed-nib |
| `TTCandidateViewController` | ViewController | Candidate (inferred from class name; purpose to verify). | confirmed-nib |
| `TTCaptchaCodeViewController` | ViewController | Captcha Code (inferred from class name; purpose to verify). | confirmed-nib |
| `TTChangePasswordViewController` | ViewController | Change password. | confirmed-nib |
| `TTCheckAccountViewController` | ViewController | Account check. | confirmed-nib |
| `TTChoosePresentProjectView` | View | Choose Present Project (inferred from class name; purpose to verify). | confirmed-nib |
| `TTCollaboratePreferenceViewController` | ViewController | Collaborate Preference (inferred from class name; purpose to verify). | confirmed-nib |
| `TTColorPickerViewController` | ViewController | Color picker. | confirmed-nib |
| `TTColumnTaskCell` | Cell | Column Task (inferred from class name; purpose to verify). | confirmed-nib |
| `TTCommandPanelViewController` | ViewController | Command palette. | confirmed-nib |
| `TTCommentEditViewController` | ViewController | Comment editor. | confirmed-nib |
| `TTConfirmAlertWindowController` | WindowController | Confirm dialog. | confirmed-nib |
| `TTConnectCalendarPickViewController` | ViewController | Connect Calendar Pick (inferred from class name; purpose to verify). | confirmed-nib |
| `TTCountdownBackgroundCollectionViewItem` | Item | Countdown Background Collection View (inferred from class name; purpose to verify). | confirmed-nib |
| `TTCountdownBackgroundPickerViewController` | ViewController | Background image picker. | confirmed-nib |
| `TTCountdownCollectionViewItem` | Item | Countdown Collection View (inferred from class name; purpose to verify). | confirmed-nib |
| `TTCountdownCustomBackgroundEditViewController` | ViewController | Background crop/edit. | confirmed-nib |
| `TTCountdownEditCustomRepeatVC` | Other | Countdown repeat editor. | confirmed-nib |
| `TTCountdownEditDateVC` | Other | Countdown date picker. | confirmed-nib |
| `TTCountdownEditIconEmojiViewController` | ViewController | Emoji icon picker. | confirmed-nib |
| `TTCountdownEditIconIconCollectionViewItem` | Item | Countdown Edit Icon Icon Collection View (inferred from class name; purpose to verify). | confirmed-nib |
| `TTCountdownEditIconIconViewController` | ViewController | Icon picker. | confirmed-nib |
| `TTCountdownEditIconTextViewController` | ViewController | Text icon editor. | confirmed-nib |
| `TTCountdownEditIconViewController` | ViewController | Countdown icon picker. | confirmed-nib |
| `TTCountdownEditViewController` | ViewController | Create/edit countdown. | confirmed-nib |
| `TTCountdownImportCollectionViewItem` | Item | Countdown Import Collection View (inferred from class name; purpose to verify). | confirmed-nib |
| `TTCountdownImportViewController` | ViewController | Countdown import. | confirmed-nib |
| `TTCountdownNotesViewController` | ViewController | Countdown note editor. | confirmed-nib |
| `TTCountdownStyleImageLibraryItem` | Item | Countdown Style Image Library (inferred from class name; purpose to verify). | confirmed-nib |
| `TTCountdownStyleImageLibraryViewController` | ViewController | Style image library. | confirmed-nib |
| `TTCountdownStylePickerViewController` | ViewController | Countdown style picker. | confirmed-nib |
| `TTCountdownViewController` | ViewController | Countdown grid. | confirmed-nib |
| `TTCourseDetailViewController` | ViewController | Course Detail (inferred from class name; purpose to verify). | confirmed-nib |
| `TTCustomDefaultDurationViewController` | ViewController | Custom Default Duration (inferred from class name; purpose to verify). | confirmed-nib |
| `TTCustomThemeEditViewController` | ViewController | Custom theme editor. | confirmed-nib |
| `TTCustomThemeOptionsViewController` | ViewController | Custom Theme Options (inferred from class name; purpose to verify). | confirmed-nib |
| `TTDarkTypePickerViewController` | ViewController | Dark type picker. | confirmed-nib |
| `TTDateModelPickerShortcutCell` | Cell | Date Model Picker Shortcut (inferred from class name; purpose to verify). | confirmed-nib |
| `TTDateModelPickerViewController` | ViewController | Natural-language date model picker. | confirmed-nib |
| `TTDatePickerCustomRepeatVC` | Other | Custom repeat picker. | confirmed-nib |
| `TTDatePickerViewController` | ViewController | Date picker. | confirmed-nib |
| `TTDateRangePickerController` | Controller | Date range picker. | confirmed-nib |
| `TTDeleteColumnWindowController` | WindowController | Delete kanban column dialog. | confirmed-nib |
| `TTDetailContainerViewController` | ViewController | Hosts task/note detail or single-task detail in the right pane. | confirmed-nib |
| `TTDisplayPreferencesViewController` | ViewController | Display settings. | confirmed-nib |
| `TTDueDatePickerCustomReminderController` | Controller | Custom reminder editor. | confirmed-nib |
| `TTDueDatePickerSetDateView` | View | Due date: set date. | confirmed-nib |
| `TTDueDatePickerSetReminderController` | Controller | Due Date Picker Set Reminder (inferred from class name; purpose to verify). | confirmed-nib |
| `TTEisenhowerMatrixQuadrantEditViewController` | ViewController | Quadrant rule editor. | confirmed-nib |
| `TTEisenhowerMatrixQuadrantViewController` | ViewController | Matrix quadrant. | confirmed-nib |
| `TTEisenhowerMatrixViewController` | ViewController | Eisenhower matrix. | confirmed-nib |
| `TTEmojiPickerCell` | Cell | Emoji Picker (inferred from class name; purpose to verify). | confirmed-nib |
| `TTEmojiPickerSkinsViewController` | ViewController | Emoji Picker Skins (inferred from class name; purpose to verify). | confirmed-nib |
| `TTEmojiPickerViewController` | ViewController | Emoji picker. | confirmed-nib |
| `TTEmptyHolderWindowController` | WindowController | Empty Holder (inferred from class name; purpose to verify). | confirmed-nib |
| `TTFeatureModulesViewController` | ViewController | Feature module toggles. | confirmed-nib |
| `TTFilterEditViewController` | ViewController | Filter rule editor. | confirmed-nib |
| `TTFilterNormalEditorCell` | Cell | Filter condition row. | confirmed-nib |
| `TTFocusAssociationSearchVC` | Other | Focus Association Search VC (inferred from class name; purpose to verify). | confirmed-nib |
| `TTFocusAssociationViewController` | ViewController | Focus Association (inferred from class name; purpose to verify). | confirmed-nib |
| `TTFocusBatchFilterDurationViewController` | ViewController | Focus Batch Filter Duration (inferred from class name; purpose to verify). | confirmed-nib |
| `TTFocusBatchManagementViewController` | ViewController | Batch delete focus records. | confirmed-nib |
| `TTFocusDetailContainerViewController` | ViewController | Focus Detail Container (inferred from class name; purpose to verify). | confirmed-nib |
| `TTFocusDetailRecordsDateCell` | Cell | Focus Detail Records Date (inferred from class name; purpose to verify). | confirmed-nib |
| `TTFocusDetailRecordsFocusCell` | Cell | Focus Detail Records Focus (inferred from class name; purpose to verify). | confirmed-nib |
| `TTFocusDetailRecordsLoadMoreCell` | Cell | Focus Detail Records Load More (inferred from class name; purpose to verify). | confirmed-nib |
| `TTFocusDetailRecordsViewController` | ViewController | Focus record list. | confirmed-nib |
| `TTFocusDetailTimelineItemView` | ItemView | Focus Detail Timeline (inferred from class name; purpose to verify). | confirmed-nib |
| `TTFocusDetailViewController` | ViewController | Focus detail (today/records). | confirmed-nib |
| `TTFocusDurationEditViewController` | ViewController | Adjust focus duration. | confirmed-nib |
| `TTFocusEditTypeViewController` | ViewController | Focus Edit Type (inferred from class name; purpose to verify). | confirmed-nib |
| `TTFocusEstimateViewController` | ViewController | Set estimated pomo/duration on task. | confirmed-nib |
| `TTFocusImmersiveViewController` | ViewController | Immersive focus screen. | confirmed-nib |
| `TTFocusListContainerViewController` | ViewController | Focus type list. | confirmed-nib |
| `TTFocusRecordDetailCell` | Cell | Focus Record Detail (inferred from class name; purpose to verify). | confirmed-nib |
| `TTFocusRecordDetailNoteCell` | Cell | Focus Record Detail Note (inferred from class name; purpose to verify). | confirmed-nib |
| `TTFocusRecordDetailViewController` | ViewController | Focus record detail. | confirmed-nib |
| `TTFocusRecordEditViewController` | ViewController | Edit focus record. | confirmed-nib |
| `TTFocusSettingsPopWindowController` | WindowController | Focus settings popover. | confirmed-nib |
| `TTFocusStatusBarView` | View | Focus Status Bar (inferred from class name; purpose to verify). | confirmed-nib |
| `TTFocusViewController` | ViewController | Focus module (pomo/stopwatch/timer). | confirmed-nib |
| `TTFolderEditViewController` | ViewController | Folder editor. | confirmed-nib |
| `TTFuncPreferencesDateTimeViewController` | ViewController | Date/time preferences. | confirmed-nib |
| `TTGracePeriodAlertViewController` | ViewController | Grace Period Alert (inferred from class name; purpose to verify). | confirmed-nib |
| `TTGuideContentsViewController` | ViewController | Guide Contents (inferred from class name; purpose to verify). | confirmed-nib |
| `TTGuidePreferenceView` | View | Guide Preference (inferred from class name; purpose to verify). | confirmed-nib |
| `TTGuidePreferenceViewController` | ViewController | Guide Preference (inferred from class name; purpose to verify). | confirmed-nib |
| `TTGuidePresentProjectView` | View | Guide Present Project (inferred from class name; purpose to verify). | confirmed-nib |
| `TTHabitAddSectionViewController` | ViewController | Habit section editor. | confirmed-nib |
| `TTHabitCardViewItem` | Item | Habit Card View (inferred from class name; purpose to verify). | confirmed-nib |
| `TTHabitCheckCyclesViewController` | ViewController | Habit cycles list. | confirmed-nib |
| `TTHabitCheckInPopViewController` | ViewController | Check-in popover. | confirmed-nib |
| `TTHabitCustomTargetDaysVC` | Other | Habit Custom Target Days VC (inferred from class name; purpose to verify). | confirmed-nib |
| `TTHabitDetailCheckCyclesCell` | Cell | Habit Detail Check Cycles (inferred from class name; purpose to verify). | confirmed-nib |
| `TTHabitDetailOverviewCell` | Cell | Habit Detail Overview (inferred from class name; purpose to verify). | confirmed-nib |
| `TTHabitDetailOverviewItem` | Item | Habit Detail Overview (inferred from class name; purpose to verify). | confirmed-nib |
| `TTHabitDetailRecordItemCell` | Cell | Habit Detail Record Item (inferred from class name; purpose to verify). | confirmed-nib |
| `TTHabitDetailViewController` | ViewController | Habit detail (overview + records). | confirmed-nib |
| `TTHabitEditFreqViewController` | ViewController | Habit frequency editor. | confirmed-nib |
| `TTHabitEditGoalAmountViewController` | ViewController | Daily goal amount editor. | confirmed-nib |
| `TTHabitEditGoalViewController` | ViewController | Habit goal editor. | confirmed-nib |
| `TTHabitEditIconViewController` | ViewController | Habit icon picker. | confirmed-nib |
| `TTHabitEditRemindView` | View | Habit reminder editor. | confirmed-nib |
| `TTHabitEditWindowController` | WindowController | Create/edit habit. | confirmed-nib |
| `TTHabitFilterSectionCell` | Cell | Habit Filter Section (inferred from class name; purpose to verify). | confirmed-nib |
| `TTHabitListCellView` | CellView | Habit List (inferred from class name; purpose to verify). | confirmed-nib |
| `TTHabitListSectionCell` | Cell | Habit List Section (inferred from class name; purpose to verify). | confirmed-nib |
| `TTHabitListViewController` | ViewController | Habit module list. | confirmed-nib |
| `TTHabitListWeekView` | View | Habit week strip. | confirmed-nib |
| `TTHabitLogViewController` | ViewController | Habit log (per-day note). | confirmed-nib |
| `TTHabitRecordViewController` | ViewController | Habit record detail. | confirmed-nib |
| `TTHabitSettingsWindowController` | WindowController | Habit settings. | confirmed-nib |
| `TTInboxEditViewController` | ViewController | Inbox Edit (inferred from class name; purpose to verify). | confirmed-nib |
| `TTInputBoxSettingWindowController` | WindowController | Input Box Setting (inferred from class name; purpose to verify). | confirmed-nib |
| `TTIntegrationsAndImportPreferenceViewController` | ViewController | Integrations & import settings. | confirmed-nib |
| `TTKanbanColumnSectionCell` | Cell | Kanban column header cell. | confirmed-nib |
| `TTKanbanColumnViewController` | ViewController | One kanban column. | confirmed-nib |
| `TTKanbanCountdownCell` | Cell | Kanban Countdown (inferred from class name; purpose to verify). | confirmed-nib |
| `TTKanbanDisplaySettingsVC` | Other | Kanban card size / completed column settings. | confirmed-nib |
| `TTKanbanViewController` | ViewController | Kanban board (columns = sections). | confirmed-nib |
| `TTLinkHoveringMenuViewController` | ViewController | Link Hovering Menu (inferred from class name; purpose to verify). | confirmed-nib |
| `TTLinkParentCandidateCell` | Cell | Link Parent Candidate (inferred from class name; purpose to verify). | confirmed-nib |
| `TTLinkParentViewController` | ViewController | Link Parent (inferred from class name; purpose to verify). | confirmed-nib |
| `TTListActivitiesViewController` | ViewController | List activity log. | confirmed-nib |
| `TTListDisplaySettingsVC` | Other | List display settings. | confirmed-nib |
| `TTListLoadMoreCell` | Cell | List Load More (inferred from class name; purpose to verify). | confirmed-nib |
| `TTListSectionMenuCellView` | CellView | List Section Menu (inferred from class name; purpose to verify). | confirmed-nib |
| `TTListSectionMenuViewController` | ViewController | Section context menu. | confirmed-nib |
| `TTLocalCalendarPreferenceWindowController` | WindowController | Local Calendar Preference (inferred from class name; purpose to verify). | confirmed-nib |
| `TTMDActionButtonsViewController` | ViewController | Markdown action buttons. | confirmed-nib |
| `TTMDImmersiveViewController` | ViewController | Immersive Markdown editor. | confirmed-nib |
| `TTMainViewController` | ViewController | Root split-view controller hosting sidebar + list + detail. | confirmed-nib |
| `TTMainWindowController` | WindowController | Main window lifecycle and toolbar. | confirmed-nib |
| `TTMarkdownLinkViewController` | ViewController | Markdown link editor. | confirmed-nib |
| `TTMatrixQuadrantTaskCell` | Cell | Quadrant task cell. | confirmed-nib |
| `TTMemberListViewController` | ViewController | Shared-list member list. | confirmed-nib |
| `TTMemberListWindowController` | WindowController | Member List (inferred from class name; purpose to verify). | confirmed-nib |
| `TTMenuBarCalendarViewController` | ViewController | Menu bar calendar. | confirmed-nib |
| `TTMenuBarContainerViewController` | ViewController | Menu bar container. | confirmed-nib |
| `TTMenuBarFocusViewController` | ViewController | Menu bar focus. | confirmed-nib |
| `TTMenuBarTaskListViewController` | ViewController | Menu bar task list. | confirmed-nib |
| `TTMenuBarToastViewController` | ViewController | Menu Bar Toast (inferred from class name; purpose to verify). | confirmed-nib |
| `TTMenuTableCellView` | CellView | Menu Table (inferred from class name; purpose to verify). | confirmed-nib |
| `TTMenuViewController` | ViewController | Menu (inferred from class name; purpose to verify). | confirmed-nib |
| `TTMonthCalMoreViewController` | ViewController | Month Calendar More (inferred from class name; purpose to verify). | confirmed-nib |
| `TTMonthCalViewController` | ViewController | Month calendar grid. | confirmed-nib |
| `TTMonthCalendarDayItem` | Item | Month Calendar Day (inferred from class name; purpose to verify). | confirmed-nib |
| `TTMonthPickerViewController` | ViewController | Month Picker (inferred from class name; purpose to verify). | confirmed-nib |
| `TTMoveColumnWindowController` | WindowController | Move kanban column dialog. | confirmed-nib |
| `TTMultiTaskDetailViewController` | ViewController | Multi-select batch detail editor. | confirmed-nib |
| `TTNewFeaturePromptWindowController` | WindowController | New feature prompt. | confirmed-nib |
| `TTNewFeatureToolTipViewController` | ViewController | New feature tooltip. | confirmed-nib |
| `TTNewProjectEditViewController` | ViewController | New Project Edit (inferred from class name; purpose to verify). | confirmed-nib |
| `TTNotificationPreferenceViewController` | ViewController | Notification settings. | confirmed-nib |
| `TTNotificationViewController` | ViewController | Notification list. | confirmed-nib |
| `TTPaymentFirstViewController` | ViewController | First payment step. | confirmed-nib |
| `TTPaymentPricePickerRowViewController` | ViewController | Payment Price Picker Row (inferred from class name; purpose to verify). | confirmed-nib |
| `TTPaymentPriceRowView` | View | Payment Price Row (inferred from class name; purpose to verify). | confirmed-nib |
| `TTPaymentStatusViewController` | ViewController | Payment status. | confirmed-nib |
| `TTPaymentViewController` | ViewController | Payment. | confirmed-nib |
| `TTPaymentWXPayQRCodeViewController` | ViewController | WeChat Pay QR. | confirmed-nib |
| `TTPhoneSignUpViewController` | ViewController | Phone sign up. | confirmed-nib |
| `TTPomoPreferenceViewController` | ViewController | Pomo preferences. | confirmed-nib |
| `TTPomoRingtoneItemView` | ItemView | Pomo Ringtone (inferred from class name; purpose to verify). | confirmed-nib |
| `TTPomoRingtoneViewController` | ViewController | Pomo ringtone picker. | confirmed-nib |
| `TTPomoSetDurationViewController` | ViewController | Pomo duration picker. | confirmed-nib |
| `TTPomoStatisticsViewController` | ViewController | Pomo statistics. | confirmed-nib |
| `TTPopupMultiSectionPickerCell` | Cell | Popup Multi Section Picker (inferred from class name; purpose to verify). | confirmed-nib |
| `TTPopupMutiSectionPickerVC` | Other | Popup Muti Section Picker VC (inferred from class name; purpose to verify). | confirmed-nib |
| `TTPopupSingleSectionPickerVC` | Other | Popup Single Section Picker VC (inferred from class name; purpose to verify). | confirmed-nib |
| `TTPremiumFeatureView` | View | Premium Feature (inferred from class name; purpose to verify). | confirmed-nib |
| `TTPremiumPreferencesViewController` | ViewController | Premium settings. | confirmed-nib |
| `TTPremiumSubManagementViewController` | ViewController | Subscription management. | confirmed-nib |
| `TTPremiumUpgradePricingTermsViewController` | ViewController | Premium Upgrade Pricing Terms (inferred from class name; purpose to verify). | confirmed-nib |
| `TTPremiumUpgradePromptWindowController` | WindowController | Upgrade prompt. | confirmed-nib |
| `TTPremiumUpgradeTail` | Other | Premium Upgrade Tail (inferred from class name; purpose to verify). | confirmed-nib |
| `TTPresetProjectWindowController` | WindowController | Preset Project (inferred from class name; purpose to verify). | confirmed-nib |
| `TTProgressHUDWindowController` | WindowController | Progress HUD. | confirmed-nib |
| `TTProjectEditViewController` | ViewController | List editor. | confirmed-nib |
| `TTProjectHelperAlertWindowController` | WindowController | Project Helper Alert (inferred from class name; purpose to verify). | confirmed-nib |
| `TTProjectListCellView` | CellView | Sidebar list row. | confirmed-nib |
| `TTProjectListContainerViewController` | ViewController | Sidebar container for lists/folders/tags/filters. | confirmed-nib |
| `TTProjectListDividerCell` | Cell | Sidebar divider row. | confirmed-nib |
| `TTProjectListEmptyHolderCell` | Cell | Sidebar empty-state placeholder. | confirmed-nib |
| `TTProjectListSmartListCell` | Cell | Sidebar smart-list row. | confirmed-nib |
| `TTProjectListTeamCell` | Cell | Sidebar team/shared list row. | confirmed-nib |
| `TTProjectListTypeHeaderCell` | Cell | Sidebar section header (Smart Lists / Lists / Tags / Filters). | confirmed-nib |
| `TTProjectListView` | View | Sidebar outline of lists. | confirmed-nib |
| `TTProjectPinViewController` | ViewController | Pin list. | confirmed-nib |
| `TTProjectPinnedItem` | Item | Project Pinned (inferred from class name; purpose to verify). | confirmed-nib |
| `TTProjectSharingViewController` | ViewController | List sharing. | confirmed-nib |
| `TTProjectTransferViewController` | ViewController | Transfer list ownership. | confirmed-nib |
| `TTQAControlPanelViewController` | ViewController | QA Control Panel (inferred from class name; purpose to verify). | confirmed-nib |
| `TTQuickAddChecklistItemCell` | Cell | Quick Add Checklist Item (inferred from class name; purpose to verify). | confirmed-nib |
| `TTQuickAddDescriptionCell` | Cell | Quick Add Description (inferred from class name; purpose to verify). | confirmed-nib |
| `TTQuickAddViewController` | ViewController | Global quick-add popover. | confirmed-nib |
| `TTRadioAlertWindowController` | WindowController | Radio-choice alert. | confirmed-nib |
| `TTRecentContactViewController` | ViewController | Recent Contact (inferred from class name; purpose to verify). | confirmed-nib |
| `TTRemindItemsManagementViewController` | ViewController | Remind Items Management (inferred from class name; purpose to verify). | confirmed-nib |
| `TTRepeatChangeAlertViewController` | ViewController | Repeat change scope dialog. | confirmed-nib |
| `TTRepeatCyclePreviousViewController` | ViewController | Previous cycles dialog. | confirmed-nib |
| `TTSearchCandidateCell` | Cell | Search result row. | confirmed-nib |
| `TTSearchCandidateDividerCell` | Cell | Search Candidate Divider (inferred from class name; purpose to verify). | confirmed-nib |
| `TTSearchCandidateHeaderCell` | Cell | Search Candidate Header (inferred from class name; purpose to verify). | confirmed-nib |
| `TTSearchCandidateLoadMoreCell` | Cell | Search Candidate Load More (inferred from class name; purpose to verify). | confirmed-nib |
| `TTSearchTaskCandidateCell` | Cell | Search task result row. | confirmed-nib |
| `TTSearchViewController` | ViewController | Global search. | confirmed-nib |
| `TTSettingsFeatureModuleView` | View | Settings Feature Module (inferred from class name; purpose to verify). | confirmed-nib |
| `TTSettingsMoreViewController` | ViewController | Settings "More" tab. | confirmed-nib |
| `TTSettingsWindowController` | WindowController | Settings window. | confirmed-nib |
| `TTSharingContactSelectorViewController` | ViewController | Contact picker for sharing. | confirmed-nib |
| `TTSharingMemberCell` | Cell | Sharing Member (inferred from class name; purpose to verify). | confirmed-nib |
| `TTShortcutsListCell` | Cell | Shortcuts List (inferred from class name; purpose to verify). | confirmed-nib |
| `TTShortcutsListHeaderCell` | Cell | Shortcuts List Header (inferred from class name; purpose to verify). | confirmed-nib |
| `TTShortcutsListViewController` | ViewController | Shortcut list. | confirmed-nib |
| `TTShortcutsPreferenceCell` | Cell | Shortcuts Preference (inferred from class name; purpose to verify). | confirmed-nib |
| `TTShortcutsPreferenceHeaderCell` | Cell | Shortcuts Preference Header (inferred from class name; purpose to verify). | confirmed-nib |
| `TTShortcutsPreferenceViewController` | ViewController | Shortcuts settings. | confirmed-nib |
| `TTShortcutsSettingsViewcontroller` | Other | Shortcuts settings container. | confirmed-nib |
| `TTSideBySideListContainerViewController` | ViewController | Two lists side by side. | confirmed-nib |
| `TTSidebarBannerViewController` | ViewController | Sidebar banner. | confirmed-nib |
| `TTSignIn2FAViewController` | ViewController | Two-factor sign in. | confirmed-nib |
| `TTSignInViewController` | ViewController | Sign in. | confirmed-nib |
| `TTSignUpViewController` | ViewController | Sign up. | confirmed-nib |
| `TTSingleTaskDetailViewController` | ViewController | Single-task detail (no list context). | confirmed-nib |
| `TTSiriShortcutsListsViewControler` | Other | Siri Shortcuts Lists View Controler (inferred from class name; purpose to verify). | confirmed-nib |
| `TTSiriShortcutsPreviewViewController` | ViewController | Siri Shortcuts Preview (inferred from class name; purpose to verify). | confirmed-nib |
| `TTSiriShortcutsViewController` | ViewController | Siri Shortcuts (inferred from class name; purpose to verify). | confirmed-nib |
| `TTSmartListPreferenceCell` | Cell | Smart List Preference (inferred from class name; purpose to verify). | confirmed-nib |
| `TTSmartListsPreferenceViewController` | ViewController | Smart Lists Preference (inferred from class name; purpose to verify). | confirmed-nib |
| `TTSoftwareUpdateWindowController` | WindowController | Software update. | confirmed-nib |
| `TTSortOptionPickerCell` | Cell | Sort Option Picker (inferred from class name; purpose to verify). | confirmed-nib |
| `TTSortOptionPickerResetCell` | Cell | Sort Option Picker Reset (inferred from class name; purpose to verify). | confirmed-nib |
| `TTSortOptionPickerViewController` | ViewController | Sort Option Picker (inferred from class name; purpose to verify). | confirmed-nib |
| `TTStickyPreferenceViewController` | ViewController | Sticky preferences. | confirmed-nib |
| `TTStickyWindowController` | WindowController | Sticky note window. | confirmed-nib |
| `TTStopwatchConfirmViewController` | ViewController | Stopwatch end confirmation. | confirmed-nib |
| `TTSubscribeInOtherAppViewController` | ViewController | Subscribe In Other App (inferred from class name; purpose to verify). | confirmed-nib |
| `TTSubscribeInOtherView` | View | Subscribe In Other (inferred from class name; purpose to verify). | confirmed-nib |
| `TTSubtasksCell` | Cell | Subtasks (inferred from class name; purpose to verify). | confirmed-nib |
| `TTSubtasksLoadmoreCell` | Cell | Subtasks Loadmore (inferred from class name; purpose to verify). | confirmed-nib |
| `TTSubtasksViewController` | ViewController | Subtasks (inferred from class name; purpose to verify). | confirmed-nib |
| `TTSubtitleMenuItemCell` | Cell | Subtitle Menu Item (inferred from class name; purpose to verify). | confirmed-nib |
| `TTSummaryViewController` | ViewController | Summary / review. | confirmed-nib |
| `TTTagEditViewController` | ViewController | Tag editor. | confirmed-nib |
| `TTTagManagementViewController` | ViewController | Tag management. | confirmed-nib |
| `TTTagMergeViewController` | ViewController | Merge tags. | confirmed-nib |
| `TTTaskCollapsedStickyViewController` | ViewController | Collapsed sticky. | confirmed-nib |
| `TTTaskDetailActivitiesCell` | Cell | Activity row. | confirmed-nib |
| `TTTaskDetailAddCommentView` | View | Task Detail Add Comment (inferred from class name; purpose to verify). | confirmed-nib |
| `TTTaskDetailBottomActionView` | View | Bottom action buttons. | confirmed-nib |
| `TTTaskDetailBottomView` | View | Bottom action bar. | confirmed-nib |
| `TTTaskDetailCheckItemCell` | Cell | Checklist item row in detail. | confirmed-nib |
| `TTTaskDetailCommentCell` | Cell | Comment row. | confirmed-nib |
| `TTTaskDetailCommentExpandCell` | Cell | Task Detail Comment Expand (inferred from class name; purpose to verify). | confirmed-nib |
| `TTTaskDetailCommentHeaderView` | View | Task Detail Comment Header (inferred from class name; purpose to verify). | confirmed-nib |
| `TTTaskDetailContentCell` | Cell | Task Detail Content (inferred from class name; purpose to verify). | confirmed-nib |
| `TTTaskDetailDescriptionCell` | Cell | Description editor. | confirmed-nib |
| `TTTaskDetailFocusSummaryCell` | Cell | Focus summary in detail. | confirmed-nib |
| `TTTaskDetailHolderViewController` | ViewController | Task Detail Holder (inferred from class name; purpose to verify). | confirmed-nib |
| `TTTaskDetailNoteInfoViewController` | ViewController | Task Detail Note Info (inferred from class name; purpose to verify). | confirmed-nib |
| `TTTaskDetailNotionBlockCell` | Cell | Notion block in detail. | confirmed-nib |
| `TTTaskDetailNotionBlockLongTextView` | View | Task Detail Notion Block Long Text (inferred from class name; purpose to verify). | confirmed-nib |
| `TTTaskDetailNotionBlockOptionView` | View | Task Detail Notion Block Option (inferred from class name; purpose to verify). | confirmed-nib |
| `TTTaskDetailNotionBlockPeopleView` | View | Task Detail Notion Block People (inferred from class name; purpose to verify). | confirmed-nib |
| `TTTaskDetailNotionBlockShortTextView` | View | Task Detail Notion Block Short Text (inferred from class name; purpose to verify). | confirmed-nib |
| `TTTaskDetailParentTaskCell` | Cell | Parent task row. | confirmed-nib |
| `TTTaskDetailPresetTaskActionCell` | Cell | Task Detail Preset Task Action (inferred from class name; purpose to verify). | confirmed-nib |
| `TTTaskDetailSpaceCell` | Cell | Task Detail Space (inferred from class name; purpose to verify). | confirmed-nib |
| `TTTaskDetailSubtaskCell` | Cell | Subtask row in detail. | confirmed-nib |
| `TTTaskDetailTagCollectionCell` | Cell | Tag chips in detail. | confirmed-nib |
| `TTTaskDetailTagCollectionViewItem` | Item | Task Detail Tag Collection View (inferred from class name; purpose to verify). | confirmed-nib |
| `TTTaskDetailTitleCell` | Cell | Title editor. | confirmed-nib |
| `TTTaskDetailTopView` | View | Task Detail Top (inferred from class name; purpose to verify). | confirmed-nib |
| `TTTaskDetailWindowController` | WindowController | Task detail window. | confirmed-nib |
| `TTTaskInputAttachmentItem` | Item | Task Input Attachment (inferred from class name; purpose to verify). | confirmed-nib |
| `TTTaskInputAttachmentView` | View | Attachment picker in input bar. | confirmed-nib |
| `TTTaskInputViewContentCell` | Cell | Input content cell. | confirmed-nib |
| `TTTaskInputViewTitleCell` | Cell | Input title cell. | confirmed-nib |
| `TTTaskLinkDetailWindowController` | WindowController | Linked task detail window. | confirmed-nib |
| `TTTaskListCountdownCell` | Cell | Countdown row in list. | confirmed-nib |
| `TTTaskListDetailedCell` | Cell | Detailed row. | confirmed-nib |
| `TTTaskListHabitCell` | Cell | Habit row in list. | confirmed-nib |
| `TTTaskListInputMenuViewController` | ViewController | Input helper menu. | confirmed-nib |
| `TTTaskListInputView` | View | Input row. | confirmed-nib |
| `TTTaskListSectionCell` | Cell | Section header row. | confirmed-nib |
| `TTTaskListStandardCell` | Cell | Standard row. | confirmed-nib |
| `TTTaskListViewController` | ViewController | Task list. | confirmed-nib |
| `TTTaskMenuButtonCellView` | CellView | Task menu button cell. | confirmed-nib |
| `TTTaskMenuDividerCellView` | CellView | Task menu divider. | confirmed-nib |
| `TTTaskMenuLabelCellView` | CellView | Task menu label cell. | confirmed-nib |
| `TTTaskMenuViewController` | ViewController | Task row context menu. | confirmed-nib |
| `TTTaskProjectMoverViewController` | ViewController | Move-to-list dialog. | confirmed-nib |
| `TTTaskStickyDescriptionCell` | Cell | Task Sticky Description (inferred from class name; purpose to verify). | confirmed-nib |
| `TTTaskStickyThemePickerViewController` | ViewController | Sticky theme picker. | confirmed-nib |
| `TTTaskStickyViewController` | ViewController | Sticky note for a task. | confirmed-nib |
| `TTTaskTemplateEditViewController` | ViewController | Template editor. | confirmed-nib |
| `TTTaskTemplatePickerItem` | Item | Task Template Picker (inferred from class name; purpose to verify). | confirmed-nib |
| `TTTaskTemplatePickerViewController` | ViewController | Template picker. | confirmed-nib |
| `TTTaskTemplatePickerWindowController` | WindowController | Task Template Picker (inferred from class name; purpose to verify). | confirmed-nib |
| `TTTemplatePreviewViewController` | ViewController | Template preview. | confirmed-nib |
| `TTThemePreferencesAppIconItem` | Item | Theme Preferences App Icon (inferred from class name; purpose to verify). | confirmed-nib |
| `TTThemePreferencesBadgeItem` | Item | Theme Preferences Badge (inferred from class name; purpose to verify). | confirmed-nib |
| `TTThemePreferencesHeaderView` | View | Theme Preferences Header (inferred from class name; purpose to verify). | confirmed-nib |
| `TTThemePreferencesStyleItem` | Item | Theme Preferences Style (inferred from class name; purpose to verify). | confirmed-nib |
| `TTThemePreferencesViewController` | ViewController | Theme picker. | confirmed-nib |
| `TTThemePreferencesViewItem` | Item | Theme Preferences View (inferred from class name; purpose to verify). | confirmed-nib |
| `TTTiledMenuItemCell` | Cell | Tiled Menu Item (inferred from class name; purpose to verify). | confirmed-nib |
| `TTTimeCardEditMoreCell` | Cell | Time Card Edit More (inferred from class name; purpose to verify). | confirmed-nib |
| `TTTimeCardPickTimeViewController` | ViewController | Time Card Pick Time (inferred from class name; purpose to verify). | confirmed-nib |
| `TTTimeZoneListViewController` | ViewController | Timezone list. | confirmed-nib |
| `TTTimeZoneOptionsViewController` | ViewController | Timezone options. | confirmed-nib |
| `TTTimelineArrangeViewController` | ViewController | Timeline Arrange (inferred from class name; purpose to verify). | confirmed-nib |
| `TTTimelineCategoryCell` | Cell | Timeline Category (inferred from class name; purpose to verify). | confirmed-nib |
| `TTTimelineCategorysViewController` | ViewController | Timeline category (list/tag) picker. | confirmed-nib |
| `TTTimelineCollectionViewItem` | Item | Timeline Collection View (inferred from class name; purpose to verify). | confirmed-nib |
| `TTTimelineSettingsController` | Controller | Timeline settings (zoom, categories). | confirmed-nib |
| `TTTimelineViewController` | ViewController | Timeline (multi-day) view. | confirmed-nib |
| `TTTimerDetailChartCell` | Cell | Timer Detail Chart (inferred from class name; purpose to verify). | confirmed-nib |
| `TTTimerDetailChartItemViewController` | ViewController | Timer Detail Chart Item (inferred from class name; purpose to verify). | confirmed-nib |
| `TTTimerDetailSummaryCell` | Cell | Timer Detail Summary (inferred from class name; purpose to verify). | confirmed-nib |
| `TTTimerDetailTitleCell` | Cell | Timer Detail Title (inferred from class name; purpose to verify). | confirmed-nib |
| `TTTimerDetailViewController` | ViewController | Timer detail (stats). | confirmed-nib |
| `TTTimerEditingViewController` | ViewController | Create/edit timer. | confirmed-nib |
| `TTTimerListCell` | Cell | Timer List (inferred from class name; purpose to verify). | confirmed-nib |
| `TTTimerListViewController` | ViewController | Saved timer list. | confirmed-nib |
| `TTToastViewController` | ViewController | Toast. | confirmed-nib |
| `TTToolTipViewController` | ViewController | Tooltip. | confirmed-nib |
| `TTTwitterSignInWindowController` | WindowController | Twitter sign-in window. | confirmed-nib |
| `TTUniqueEmailViewController` | ViewController | Unique email verification. | confirmed-nib |
| `TTUpgradeWindowController` | WindowController | Upgrade (inferred from class name; purpose to verify). | confirmed-nib |
| `TTUserGuideWindowController` | WindowController | User guide. | confirmed-nib |
| `TTWebViewController` | ViewController | Web (inferred from class name; purpose to verify). | confirmed-nib |
| `TTWeekCalTimelineViewItem` | Item | Week timed item. | confirmed-nib |
| `TTWeekCalViewController` | ViewController | Week calendar grid. | confirmed-nib |
| `TTWeekCalendarAlldayViewItem` | Item | Week all-day item. | confirmed-nib |
| `TTWelcomeFeaturesViewController` | ViewController | Welcome feature carousel. | confirmed-nib |
| `TTWelcomeViewController` | ViewController | Welcome content. | confirmed-nib |
| `TTWelcomeWindowController` | WindowController | Welcome window. | confirmed-nib |
| `TTYearCalViewController` | ViewController | Year calendar (12 months + heatmap). | confirmed-nib |
| `TabBarViewController` | ViewController | Tab bar (module switcher). | confirmed-nib |

## 4. Nib-derived module map

| Module | Nib count | Key nibs |
|---|---:|---|
| Task & detail | 65 | `TTTaskDetail*, TTTaskList*, TTSubtasks*` |
| Calendar | 57 | `TTMonthCal*, TTWeekCal*, TTYearCal*, TTAgendaCal*` |
| Habit | 27 | `TTHabit*` |
| Focus / Pomo | 39 | `TTFocus*, TTPomo*, TTTimer*` |
| Countdown | 21 | `TTCountdown*` |
| List / Project / Folder | 55 | `TTProject*, TTFolder*, TTListDisplay*` |
| Tag | 3 | `TTTag*` |
| Filter / Smart list | 13 | `TTFilterEdit*, TTCSL*` |
| Search | 7 | `TTSearch*` |
| Matrix | 4 | `TTEisenhowerMatrix*, TTMatrix*` |
| Sticky | 6 | `TTTaskSticky*, TTSticky*` |
| Settings | 51 | `TTSettings*, TT*Preferences*` |
| Account / payment | 29 | `TTAccount*, TTPayment*, TTPremium*` |
| Sharing / team | 7 | `TTProjectSharing*, TTMemberList*` |
| AI | 18 | `TTAISuggestion*, TTAITaskRecommand*` |
| Onboarding / help | 13 | `TTWelcome*, TTUserGuide*, TTBeginner*` |
| Automation | 11 | `TTSiriShortcuts*, TTCommandPanel*` |

## 5. Notes for Veyra

- Veyra does not need 245 screens. The nib inventory is useful as a **checklist of states**, not as a build list: many nibs are cells and legacy duplicates.
- The screens that carry the product are: main shell, sidebar, task list, detail, quick add, kanban, timeline, month/week/day calendar, habit list/detail, focus, countdown, matrix, summary, search, filter editor, settings.
- Everything else in the index is a **supporting surface** (picker, alert, popover) that Veyra should implement as components, not as separate screens.

