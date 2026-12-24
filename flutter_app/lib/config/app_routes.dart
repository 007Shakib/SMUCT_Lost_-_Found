import 'package:flutter/material.dart';
import '../screens/auth/login_screen.dart';
import '../screens/auth/register_screen.dart';
import '../screens/auth/forgot_password_screen.dart';
import '../screens/home/main_navigation_screen.dart';
import '../screens/feed/home_feed_screen.dart';
import '../screens/feed/search_filter_screen.dart';
import '../screens/feed/item_detail_screen.dart';
import '../screens/items/report_item_screen.dart';
import '../screens/items/my_posts_screen.dart';
import '../screens/claims/submit_claim_screen.dart';
import '../screens/claims/my_claims_screen.dart';
import '../screens/profile/profile_screen.dart';
import '../screens/notifications/notification_screen.dart';
import '../screens/admin/admin_dashboard_screen.dart';

/// Centralized Named Routes for SMUCT Lost & Found Portal
class AppRoutes {
  static const String splash = '/';
  static const String login = '/login';
  static const String register = '/register';
  static const String forgotPassword = '/forgot-password';
  static const String home = '/home';
  static const String homeFeed = '/home-feed';
  static const String searchFilter = '/search-filter';
  static const String itemDetail = '/item-detail';
  static const String reportItem = '/report-item';
  static const String editItem = '/edit-item';
  static const String myPosts = '/my-posts';
  static const String savedItems = '/saved';
  static const String submitClaim = '/submit-claim';
  static const String myClaims = '/my-claims';
  static const String profile = '/profile';
  static const String notifications = '/notifications';
  static const String adminDashboard = '/admin';
  static const String manageUsers = '/admin/users';
  static const String moderatePosts = '/admin/posts';
  static const String approveClaims = '/admin/claims';
  static const String platformStats = '/admin/stats';

  static Map<String, WidgetBuilder> getRoutes() {
    return {
      login: (context) => const LoginScreen(),
      register: (context) => const RegisterScreen(),
      forgotPassword: (context) => const ForgotPasswordScreen(),
      home: (context) => const MainNavigationScreen(),
      homeFeed: (context) => const HomeFeedScreen(),
      searchFilter: (context) => const SearchFilterScreen(),
      itemDetail: (context) => const ItemDetailScreen(),
      reportItem: (context) => const ReportItemScreen(),
      myPosts: (context) => const MyPostsScreen(),
      savedItems: (context) => const MainNavigationScreen(initialIndex: 1),
      submitClaim: (context) => const SubmitClaimScreen(),
      myClaims: (context) => const MyClaimsScreen(),
      profile: (context) => const ProfileScreen(),
      notifications: (context) => const NotificationScreen(),
      adminDashboard: (context) => const AdminDashboardScreen(),
      manageUsers: (context) => const AdminDashboardScreen(),
      moderatePosts: (context) => const AdminDashboardScreen(),
      approveClaims: (context) => const AdminDashboardScreen(),
      platformStats: (context) => const AdminDashboardScreen(),
    };
  }
}
