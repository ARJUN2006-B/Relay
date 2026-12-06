import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:fleet_checkpoint_app/main.dart';
import 'package:fleet_checkpoint_app/models/checkpoint.dart';
import 'package:fleet_checkpoint_app/models/user.dart';
import 'package:fleet_checkpoint_app/models/vehicle_route.dart';
import 'package:fleet_checkpoint_app/providers/auth_provider.dart';
import 'package:fleet_checkpoint_app/providers/routes_provider.dart';
import 'package:fleet_checkpoint_app/utils/time_format.dart';
import 'package:fleet_checkpoint_app/widgets/custom_app_bar.dart';

void main() {
  testWidgets('App initializes with Material 3 and routes unauthenticated user to LoginScreen',
      (WidgetTester tester) async {
    await tester.pumpWidget(const ProviderScope(child: FleetCheckpointApp()));
    await tester.pumpAndSettle();

    expect(find.text('Fleet Checkpoint Tracker'), findsOneWidget);
    expect(find.widgetWithText(FilledButton, 'Log In'), findsOneWidget);
    final materialApp = tester.widget<MaterialApp>(find.byType(MaterialApp));
    expect(materialApp.theme?.useMaterial3, isTrue);
  });

  test('AuthNotifier registers, authenticates by role, updates, and logs out', () {
    final container = ProviderContainer();
    addTearDown(container.dispose);

    final notifier = container.read(authProvider.notifier);

    const manager = User(
      username: 'mgr1',
      email: 'mgr@fleet.test',
      phone: '9999999999',
      password: 'secret',
      role: UserRole.manager,
      vehiclePlate: 'KA01AB1234',
    );

    expect(notifier.signUp(manager), isNull);
    expect(notifier.signUp(manager), isNotNull); // Duplicate username rejected

    // Wrong password rejected
    expect(notifier.login(username: 'mgr1', password: 'wrong'), isNotNull);
    // Valid login succeeds
    expect(notifier.login(username: 'mgr1', password: 'secret'), isNull);
    expect(container.read(authProvider).currentUser?.role, UserRole.manager);

    // Update profile
    expect(
      notifier.updateCurrentUser(
        username: 'mgr1_updated',
        phone: '8888888888',
        email: 'mgr2@fleet.test',
        password: 'newsecret',
      ),
      isNull,
    );
    expect(
      container.read(authProvider).currentUser?.username,
      'mgr1_updated',
    );

    notifier.logout();
    expect(container.read(authProvider).currentUser, isNull);
  });

  testWidgets('CustomAppBar avatar navigates to SettingsScreen, updates user, and logs out to LoginScreen',
      (WidgetTester tester) async {
    final container = ProviderContainer();
    addTearDown(container.dispose);

    final auth = container.read(authProvider.notifier);
    const driver = User(
      username: 'alex',
      email: 'alex@fleet.test',
      phone: '9876543210',
      password: 'pass123',
      role: UserRole.driver,
      vehiclePlate: 'KA05MN9999',
    );
    auth.signUp(driver);
    auth.login(username: 'alex', password: 'pass123');

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const FleetCheckpointApp(),
      ),
    );
    await tester.pumpAndSettle();

    // Verify CustomAppBar is shown on DriverDashboardScreen with CircleAvatar leading
    expect(find.byType(CustomAppBar), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(CustomAppBar),
        matching: find.byType(CircleAvatar),
      ),
      findsOneWidget,
    );
    expect(find.text('A'), findsOneWidget);

    // Tap the top-left CircleAvatar GestureDetector to navigate to SettingsScreen
    await tester.tap(find.byKey(const Key('custom_app_bar_avatar_gesture')));
    await tester.pumpAndSettle();

    expect(find.text('Settings'), findsOneWidget);
    expect(find.widgetWithText(TextFormField, 'alex'), findsOneWidget);
    expect(find.widgetWithText(TextFormField, '9876543210'), findsOneWidget);
    expect(find.widgetWithText(TextFormField, 'alex@fleet.test'), findsOneWidget);

    // Update username & phone
    await tester.enterText(
      find.widgetWithText(TextFormField, 'alex'),
      'alex_new',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, '9876543210'),
      '9000000001',
    );
    await tester.tap(find.widgetWithText(FilledButton, 'Update'));
    await tester.pumpAndSettle();

    expect(container.read(authProvider).currentUser?.username, 'alex_new');
    expect(container.read(authProvider).currentUser?.phone, '9000000001');

    // Logout clears session and redirects to Login Screen
    await tester.tap(find.widgetWithText(OutlinedButton, 'Logout'));
    await tester.pumpAndSettle();

    expect(container.read(authProvider).currentUser, isNull);
    expect(find.widgetWithText(FilledButton, 'Log In'), findsOneWidget);
  });

  testWidgets('SignupScreen and LoginScreen support Driver, Manager, and conditional Admin PIN routing',
      (WidgetTester tester) async {
    await tester.pumpWidget(const ProviderScope(child: FleetCheckpointApp()));
    await tester.pumpAndSettle();

    // Navigate to SignupScreen
    await tester.tap(find.text("Don't have an account? Sign Up"));
    await tester.pumpAndSettle();

    expect(find.text('Sign Up'), findsWidgets);
    expect(find.widgetWithText(TextFormField, 'Admin PIN'), findsNothing);

    // Switch role to Admin -> Admin PIN appears conditionally
    await tester.tap(find.text('Admin'));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(TextFormField, 'Admin PIN'), findsOneWidget);

    await tester.enterText(
      find.widgetWithText(TextFormField, 'Username'),
      'rootadmin',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Email'),
      'admin@fleet.test',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Phone'),
      '9111111111',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Password'),
      'adminpass',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Admin PIN'),
      '4321',
    );

    await tester.ensureVisible(find.widgetWithText(FilledButton, 'Sign Up'));
    await tester.tap(find.widgetWithText(FilledButton, 'Sign Up'));
    await tester.pumpAndSettle();

    // Redirected to LoginScreen
    expect(find.widgetWithText(FilledButton, 'Log In'), findsOneWidget);

    // Entering admin username dynamically displays Admin PIN
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Username'),
      'rootadmin',
    );
    await tester.pumpAndSettle();
    expect(find.widgetWithText(TextFormField, 'Admin PIN'), findsOneWidget);

    await tester.enterText(
      find.widgetWithText(TextFormField, 'Password'),
      'adminpass',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Admin PIN'),
      '4321',
    );
    await tester.ensureVisible(find.widgetWithText(FilledButton, 'Log In'));
    await tester.tap(find.widgetWithText(FilledButton, 'Log In'));
    await tester.pumpAndSettle();

    expect(find.text('Admin Panel (Deferred)'), findsOneWidget);
  });

  testWidgets('Signup and Login route Manager and Driver to their dashboards',
      (WidgetTester tester) async {
    final container = ProviderContainer();
    addTearDown(container.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const FleetCheckpointApp(),
      ),
    );
    await tester.pumpAndSettle();

    // Sign up a Manager
    await tester.tap(find.text("Don't have an account? Sign Up"));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Manager'));
    await tester.pumpAndSettle();

    await tester.enterText(find.widgetWithText(TextFormField, 'Username'), 'mgr_bob');
    await tester.enterText(find.widgetWithText(TextFormField, 'Email'), 'bob@fleet.test');
    await tester.enterText(find.widgetWithText(TextFormField, 'Phone'), '9222222222');
    await tester.enterText(find.widgetWithText(TextFormField, 'Password'), 'mgrpass');
    await tester.ensureVisible(find.widgetWithText(FilledButton, 'Sign Up'));
    await tester.tap(find.widgetWithText(FilledButton, 'Sign Up'));
    await tester.pumpAndSettle();

    // Log in as Manager
    await tester.enterText(find.widgetWithText(TextFormField, 'Username'), 'mgr_bob');
    await tester.enterText(find.widgetWithText(TextFormField, 'Password'), 'mgrpass');
    await tester.ensureVisible(find.widgetWithText(FilledButton, 'Log In'));
    await tester.tap(find.widgetWithText(FilledButton, 'Log In'));
    await tester.pumpAndSettle();

    expect(find.text('Manager Dashboard'), findsWidgets);

    // Logout via SettingsScreen
    await tester.tap(find.byKey(const Key('custom_app_bar_avatar_gesture')));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.widgetWithText(OutlinedButton, 'Logout'));
    await tester.tap(find.widgetWithText(OutlinedButton, 'Logout'));
    await tester.pumpAndSettle();

    // Sign up a Driver
    await tester.tap(find.text("Don't have an account? Sign Up"));
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextFormField, 'Username'), 'drv_sam');
    await tester.enterText(find.widgetWithText(TextFormField, 'Email'), 'sam@fleet.test');
    await tester.enterText(find.widgetWithText(TextFormField, 'Phone'), '9333333333');
    await tester.enterText(find.widgetWithText(TextFormField, 'Password'), 'drvpass');
    await tester.enterText(find.widgetWithText(TextFormField, 'Vehicle Plate'), 'KA01DR0001');
    await tester.ensureVisible(find.widgetWithText(FilledButton, 'Sign Up'));
    await tester.tap(find.widgetWithText(FilledButton, 'Sign Up'));
    await tester.pumpAndSettle();

    // Log in as Driver
    await tester.enterText(find.widgetWithText(TextFormField, 'Username'), 'drv_sam');
    await tester.enterText(find.widgetWithText(TextFormField, 'Password'), 'drvpass');
    await tester.ensureVisible(find.widgetWithText(FilledButton, 'Log In'));
    await tester.tap(find.widgetWithText(FilledButton, 'Log In'));
    await tester.pumpAndSettle();

    expect(find.text('Driver Dashboard'), findsWidgets);
  });

  testWidgets('ManagerDashboardScreen displays CustomAppBar, centerFloat + FAB, and ordered navigation cards',
      (WidgetTester tester) async {
    final container = ProviderContainer();
    addTearDown(container.dispose);

    final auth = container.read(authProvider.notifier);
    const manager = User(
      username: 'mgr_dash',
      email: 'mgr_dash@fleet.test',
      phone: '9444444444',
      password: 'pass',
      role: UserRole.manager,
      vehiclePlate: '',
    );
    auth.signUp(manager);
    auth.login(username: 'mgr_dash', password: 'pass');

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const FleetCheckpointApp(),
      ),
    );
    await tester.pumpAndSettle();

    // Verify CustomAppBar and centerFloat FAB
    expect(find.byType(CustomAppBar), findsOneWidget);
    final scaffold = tester.widget<Scaffold>(find.byType(Scaffold));
    expect(
      scaffold.floatingActionButtonLocation,
      FloatingActionButtonLocation.centerFloat,
    );
    expect(find.byIcon(Icons.add), findsOneWidget);

    // Verify vertical order of the 3 Card tiles
    final trackingRect = tester.getRect(find.byKey(const Key('manager_tracking_box')));
    final editRect = tester.getRect(find.byKey(const Key('manager_edit_checkpoints_box')));
    final analyticsRect = tester.getRect(find.byKey(const Key('manager_time_delay_box')));
    expect(trackingRect.top < editRect.top, isTrue);
    expect(editRect.top < analyticsRect.top, isTrue);

    // Tap Tracking Box -> ManagerTrackingScreen
    await tester.tap(find.byKey(const Key('manager_tracking_box')));
    await tester.pumpAndSettle();
    expect(find.text('Manager Tracking'), findsWidgets);
    await tester.pageBack();
    await tester.pumpAndSettle();

    // Tap Edit Checkpoints Box -> EditCheckpointsScreen
    await tester.tap(find.byKey(const Key('manager_edit_checkpoints_box')));
    await tester.pumpAndSettle();
    expect(find.text('Edit Checkpoints'), findsWidgets);
    await tester.pageBack();
    await tester.pumpAndSettle();

    // Tap Time & Delay Box -> TimeAnalyticsScreen
    await tester.tap(find.byKey(const Key('manager_time_delay_box')));
    await tester.pumpAndSettle();
    expect(find.text('Time & Delay Analytics'), findsWidgets);
    await tester.pageBack();
    await tester.pumpAndSettle();

    // Tap + FAB -> AddVehicleCheckpointsScreen
    await tester.tap(find.byIcon(Icons.add));
    await tester.pumpAndSettle();
    expect(find.text('Add Vehicle & Checkpoints'), findsWidgets);
  });

  testWidgets('AddVehicleCheckpointsScreen builds N dynamic checkpoints, compiles route, and pushReplaces to ManagerTrackingScreen',
      (WidgetTester tester) async {
    final container = ProviderContainer();
    addTearDown(container.dispose);

    final auth = container.read(authProvider.notifier);
    const manager = User(
      username: 'mgr_add',
      email: 'mgr_add@fleet.test',
      phone: '9555555555',
      password: 'pass',
      role: UserRole.manager,
      vehiclePlate: '',
    );
    auth.signUp(manager);
    auth.login(username: 'mgr_add', password: 'pass');

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const FleetCheckpointApp(),
      ),
    );
    await tester.pumpAndSettle();

    // Navigate to AddVehicleCheckpointsScreen via + FAB
    await tester.tap(find.byIcon(Icons.add));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byKey(const Key('add_vehicle_plate_field')),
      'MH12PQ7788',
    );
    await tester.enterText(
      find.byKey(const Key('add_driver_number_field')),
      'DRV-77',
    );
    await tester.enterText(
      find.byKey(const Key('add_checkpoint_count_field')),
      '2',
    );
    await tester.pumpAndSettle();

    // Verify 2 dynamic checkpoint cards and disabled driver-only checkboxes
    expect(find.byKey(const Key('checkpoint_form_card_0')), findsOneWidget);
    expect(find.byKey(const Key('checkpoint_form_card_1')), findsOneWidget);
    final disabledCheckboxes = tester.widgetList<CheckboxListTile>(
      find.byType(CheckboxListTile),
    );
    expect(disabledCheckboxes.length, 4);
    for (final cb in disabledCheckboxes) {
      expect(cb.onChanged, isNull);
    }

    await tester.enterText(
      find.byKey(const Key('checkpoint_place_field_0')),
      'Pune Depot',
    );
    await tester.enterText(
      find.byKey(const Key('checkpoint_place_field_1')),
      'Mumbai Hub',
    );

    // Pick finalEstimatedTime using 24-hour TimePicker
    await tester.ensureVisible(find.byKey(const Key('final_estimated_time_tile')));
    await tester.tap(find.byKey(const Key('final_estimated_time_tile')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();

    // Tap Create button
    await tester.ensureVisible(find.byKey(const Key('create_route_button')));
    await tester.tap(find.byKey(const Key('create_route_button')));
    await tester.pumpAndSettle();

    // Verify route stored in routesProvider and navigated to ManagerTrackingScreen
    final routes = container.read(routesProvider);
    expect(routes.length, 1);
    expect(routes.first.vehiclePlate, 'MH12PQ7788');
    expect(routes.first.driverNumber, 'DRV-77');
    expect(routes.first.checkpoints.length, 2);
    expect(routes.first.checkpoints[0].placeName, 'Pune Depot');
    expect(routes.first.checkpoints[1].placeName, 'Mumbai Hub');
    expect(find.text('Manager Tracking'), findsWidgets);
  });

  testWidgets('ManagerTrackingScreen shows read-only checkpoint data and EditCheckpointsScreen updates/deletes checkpoints',
      (WidgetTester tester) async {
    final container = ProviderContainer();
    addTearDown(container.dispose);

    final auth = container.read(authProvider.notifier);
    const manager = User(
      username: 'mgr_track',
      email: 'mgr_track@fleet.test',
      phone: '9666666666',
      password: 'pass',
      role: UserRole.manager,
      vehiclePlate: '',
    );
    auth.signUp(manager);
    auth.login(username: 'mgr_track', password: 'pass');

    container.read(routesProvider.notifier).addRoute(
          const VehicleRoute(
            vehiclePlate: 'KA09ZZ1111',
            driverNumber: 'DRV-9',
            finalEstimatedTime: TimeOfDay(hour: 18, minute: 0),
            checkpoints: [
              Checkpoint(
                id: 'cp-a',
                placeName: 'Hub One',
                estimatedTime: TimeOfDay(hour: 10, minute: 15),
                reachedTime: TimeOfDay(hour: 10, minute: 45),
                isReached: true,
                isDelayed: true,
                delayReason: 'Traffic jam',
              ),
              Checkpoint(
                id: 'cp-b',
                placeName: 'Hub Two',
                estimatedTime: TimeOfDay(hour: 14, minute: 0),
              ),
            ],
          ),
        );

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const FleetCheckpointApp(),
      ),
    );
    await tester.pumpAndSettle();

    // Verify ManagerTrackingScreen read-only widgets
    await tester.tap(find.byKey(const Key('manager_tracking_box')));
    await tester.pumpAndSettle();

    expect(find.text('Vehicle: KA09ZZ1111'), findsOneWidget);
    expect(find.text('Hub One'), findsOneWidget);
    expect(find.text('10:15'), findsOneWidget);
    expect(find.text('10:45'), findsOneWidget);
    expect(find.text('Traffic jam'), findsOneWidget);

    for (final field in tester.widgetList<TextFormField>(find.byType(TextFormField))) {
      expect(field.enabled, isFalse);
    }
    for (final cb in tester.widgetList<CheckboxListTile>(find.byType(CheckboxListTile))) {
      expect(cb.onChanged, isNull);
    }

    // Back to dashboard and open EditCheckpointsScreen
    await tester.pageBack();
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('manager_edit_checkpoints_box')));
    await tester.pumpAndSettle();

    // Update Hub One -> Hub One Updated
    await tester.enterText(
      find.byKey(const Key('edit_place_field_cp-a')),
      'Hub One Updated',
    );
    await tester.tap(find.byKey(const Key('save_cp_button_cp-a')));
    await tester.pumpAndSettle();

    expect(
      container.read(routesProvider).first.checkpoints.first.placeName,
      'Hub One Updated',
    );

    // Delete cp-b
    await tester.ensureVisible(find.byKey(const Key('delete_cp_button_cp-b')));
    await tester.tap(find.byKey(const Key('delete_cp_button_cp-b')));
    await tester.pumpAndSettle();

    expect(container.read(routesProvider).first.checkpoints.length, 1);
  });

  testWidgets('TimeAnalyticsScreen searches by driverNumber or vehiclePlate and computes HH:mm delay & reasons',
      (WidgetTester tester) async {
    final container = ProviderContainer();
    addTearDown(container.dispose);

    final auth = container.read(authProvider.notifier);
    const manager = User(
      username: 'mgr_analytics',
      email: 'mgr_a@fleet.test',
      phone: '9777777777',
      password: 'pass',
      role: UserRole.manager,
      vehiclePlate: '',
    );
    auth.signUp(manager);
    auth.login(username: 'mgr_analytics', password: 'pass');

    container.read(routesProvider.notifier).addRoute(
          const VehicleRoute(
            vehiclePlate: 'DL01AA8888',
            driverNumber: 'DRV-88',
            finalEstimatedTime: TimeOfDay(hour: 10, minute: 0), // 600 min
            checkpoints: [
              Checkpoint(
                id: 'c1',
                placeName: 'Gate 1',
                reachedTime: TimeOfDay(hour: 5, minute: 30), // 330 min
                isReached: true,
                isDelayed: true,
                delayReason: 'Road work',
              ),
              Checkpoint(
                id: 'c2',
                placeName: 'Gate 2',
                reachedTime: TimeOfDay(hour: 6, minute: 15), // 375 min
                isReached: true,
                delayReason: '   ',
              ),
              Checkpoint(
                id: 'c3',
                placeName: 'Gate 3',
                isDelayed: true,
                delayReason: 'Fuel stop',
              ),
            ],
          ),
        );

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const FleetCheckpointApp(),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('manager_time_delay_box')));
    await tester.pumpAndSettle();

    // Search by driverNumber
    await tester.enterText(
      find.byKey(const Key('analytics_search_field')),
      'DRV-88',
    );
    await tester.tap(find.byKey(const Key('analytics_search_button')));
    await tester.pumpAndSettle();

    expect(find.text('705 min'), findsOneWidget);
    expect(find.text('600 min'), findsOneWidget);
    expect(find.text('01:45'), findsOneWidget);
    expect(find.text('Delay Reasons (2)'), findsOneWidget);
    expect(find.text('Road work'), findsOneWidget);
    expect(find.text('Fuel stop'), findsOneWidget);

    // Search by vehiclePlate
    await tester.enterText(
      find.byKey(const Key('analytics_search_field')),
      'DL01AA8888',
    );
    await tester.tap(find.byKey(const Key('analytics_search_button')));
    await tester.pumpAndSettle();

    expect(find.text('01:45'), findsOneWidget);
  });

  testWidgets('DriverDashboardScreen and DriverTrackingScreen update shared route state for Manager views',
      (WidgetTester tester) async {
    final container = ProviderContainer();
    addTearDown(container.dispose);

    final auth = container.read(authProvider.notifier);
    const driver = User(
      username: 'drv_live',
      email: 'drv_live@fleet.test',
      phone: '9888888888',
      password: 'pass',
      role: UserRole.driver,
      vehiclePlate: 'GJ05TR5555',
    );
    const manager = User(
      username: 'mgr_live',
      email: 'mgr_live@fleet.test',
      phone: '9999999991',
      password: 'pass',
      role: UserRole.manager,
      vehiclePlate: '',
    );
    auth.signUp(driver);
    auth.signUp(manager);
    auth.login(username: 'drv_live', password: 'pass');

    container.read(routesProvider.notifier).addRoute(
          const VehicleRoute(
            vehiclePlate: 'GJ05TR5555',
            driverNumber: 'DRV-55',
            finalEstimatedTime: TimeOfDay(hour: 12, minute: 0), // 720 min
            checkpoints: [
              Checkpoint(
                id: 'drv-cp-1',
                placeName: 'Surat Hub',
                estimatedTime: TimeOfDay(hour: 11, minute: 0),
              ),
            ],
          ),
        );

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const FleetCheckpointApp(),
      ),
    );
    await tester.pumpAndSettle();

    // DriverDashboardScreen displays CustomAppBar and Tracking Card
    expect(find.byType(CustomAppBar), findsOneWidget);
    expect(find.byKey(const Key('driver_tracking_card')), findsOneWidget);

    await tester.tap(find.byKey(const Key('driver_tracking_card')));
    await tester.pumpAndSettle();

    // Read-only Text widgets display manager-entered fields
    expect(find.text('Checkpoint 1: Surat Hub'), findsOneWidget);
    expect(find.text('Estimated Time: 11:00'), findsOneWidget);
    expect(find.text('Final Estimated Time: 12:00'), findsOneWidget);

    // Delay reason TextField & Submit hidden until Delay Occurred is checked
    expect(find.byKey(const Key('driver_delay_reason_field_drv-cp-1')), findsNothing);
    expect(find.byKey(const Key('driver_submit_button_drv-cp-1')), findsNothing);

    // Check Reached Checkpoint
    await tester.tap(find.byKey(const Key('driver_reached_checkbox_drv-cp-1')));
    await tester.pumpAndSettle();
    expect(container.read(routesProvider).first.checkpoints.first.isReached, isTrue);

    // Pick 24-hour reachedTime
    await tester.tap(find.byKey(const Key('driver_reached_time_button_drv-cp-1')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    expect(
      container.read(routesProvider).first.checkpoints.first.reachedTime,
      isNotNull,
    );

    // Check Delay Occurred -> conditional delayReason + Submit appear
    await tester.tap(find.byKey(const Key('driver_delayed_checkbox_drv-cp-1')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('driver_delay_reason_field_drv-cp-1')), findsOneWidget);
    expect(find.byKey(const Key('driver_submit_button_drv-cp-1')), findsOneWidget);

    await tester.enterText(
      find.byKey(const Key('driver_delay_reason_field_drv-cp-1')),
      'Highway fog',
    );
    await tester.tap(find.byKey(const Key('driver_submit_button_drv-cp-1')));
    await tester.pumpAndSettle();

    final updatedCp = container.read(routesProvider).first.checkpoints.first;
    expect(updatedCp.isDelayed, isTrue);
    expect(updatedCp.delayReason, 'Highway fog');

    // Switch to Manager and verify ManagerTrackingScreen immediately reflects updates
    auth.logout();
    auth.login(username: 'mgr_live', password: 'pass');
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('manager_tracking_box')));
    await tester.pumpAndSettle();
    expect(find.text('Highway fog'), findsOneWidget);
  });

  test('RoutesNotifier and 24-hr time helpers operate accurately', () {
    final container = ProviderContainer();
    addTearDown(container.dispose);

    final routesNotifier = container.read(routesProvider.notifier);
    const cp1 = Checkpoint(
      id: 'cp-1',
      placeName: 'Hub A',
      estimatedTime: TimeOfDay(hour: 9, minute: 30),
    );
    const route = VehicleRoute(
      vehiclePlate: 'TN09XY4321',
      driverNumber: 'DRV-101',
      finalEstimatedTime: TimeOfDay(hour: 18, minute: 15),
      checkpoints: [cp1],
    );

    routesNotifier.addRoute(route);
    expect(routesNotifier.findByDriverOrPlate('DRV-101')?.vehiclePlate, 'TN09XY4321');
    expect(formatTime24(cp1.estimatedTime), '09:30');
    expect(timeOfDayToMinutes(const TimeOfDay(hour: 1, minute: 45)), 105);
    expect(formatMinutesToHHmm(105), '01:45');
  });
}
