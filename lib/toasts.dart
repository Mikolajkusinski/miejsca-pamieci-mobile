import 'package:flutter/material.dart';
import 'package:fluttertoast/fluttertoast.dart';
import 'package:memo_places_mobile/theme/app_colors.dart';
import 'package:memo_places_mobile/theme/app_theme.dart';

void showSuccessToast(String msg) => _show(
  msg,
  background: TerraColors.light.success,
  text: TerraColors.light.onSuccess,
);

void showErrorToast(String msg) => _show(
  msg,
  background: lightTheme.colorScheme.error,
  text: lightTheme.colorScheme.onError,
);

void showInfoToast(String msg) =>
    _show(msg, background: AppColors.ink, text: AppColors.cream);

void _show(String msg, {required Color background, required Color text}) {
  Fluttertoast.showToast(
    msg: msg,
    toastLength: Toast.LENGTH_LONG,
    gravity: ToastGravity.BOTTOM,
    timeInSecForIosWeb: 1,
    backgroundColor: background,
    textColor: text,
    fontSize: 16,
  );
}
