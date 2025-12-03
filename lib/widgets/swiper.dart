import 'package:flutter/material.dart';
import 'package:smooth_page_indicator/smooth_page_indicator.dart';
import '../model/audio_item.dart';

class Swiper extends StatelessWidget {
  final PageController pageController;
  final List<AudioItem> audioList;
  final int currentIndex;
  final Function(int) onpageChange;
  final Color color;

  const Swiper({
    super.key,
    required this.pageController,
    required this.audioList,
    required this.currentIndex,
    required this.onpageChange,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    if (audioList.isEmpty) return const SizedBox.shrink();

    final realLength = audioList.length;

    return Column(
      children: <Widget>[
        SizedBox(
          width: double.infinity,
          height: MediaQuery.of(context).size.height * .3,
          child: PageView.builder(
            controller: pageController,
            itemCount: realLength,
            onPageChanged: (index) => onpageChange(index),
            itemBuilder: (context, index) {
              final item = audioList[index];
              return AnimatedContainer(
                duration: const Duration(milliseconds: 300),
                margin: const EdgeInsets.symmetric(horizontal: 10),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(50),
                  child: Image.asset(
                    item.imagePath,
                    fit: BoxFit.cover,
                  ),
                ),
              );
            },
          ),
        ),
        const SizedBox(height: 15),
        SmoothPageIndicator(
          controller: pageController,
          count: realLength,
          axisDirection: Axis.horizontal,
          effect: SlideEffect(
            spacing: 8.0,
            radius: 4.0,
            dotWidth: 24.0,
            dotHeight: 16.0,
            paintStyle: PaintingStyle.stroke,
            strokeWidth: 1.5,
            dotColor: Colors.grey,
            activeDotColor: color,
          ),
        ),
      ],
    );
  }
}
